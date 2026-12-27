import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/driver_models.dart';
import 'api_client.dart';

class SyncRunResult {
  final int syncedCount;
  final int failedCount;
  final int remainingCount;

  const SyncRunResult({
    required this.syncedCount,
    required this.failedCount,
    required this.remainingCount,
  });
}

class OfflineQueueService extends ChangeNotifier {
  static const String _keyQueue = 'driver_offline_queue_v1';

  final ApiClient apiClient;
  final List<OfflineOperation> _queue = [];
  bool _isSyncing = false;

  OfflineQueueService({required this.apiClient});

  List<OfflineOperation> get pendingOperations => List.unmodifiable(_queue);
  int get pendingCount => _queue.length;
  bool get hasPendingOperations => _queue.isNotEmpty;
  bool get isSyncing => _isSyncing;

  static String generateOperationId(String prefix) {
    final rand = Random.secure();
    final bytes = List<int>.generate(8, (_) => rand.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${prefix}_${DateTime.now().millisecondsSinceEpoch}_$hex';
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyQueue);
    _queue.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List;
        for (final item in list) {
          if (item is Map) {
            _queue.add(OfflineOperation.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyQueue, jsonEncode(_queue.map((e) => e.toJson()).toList()));
  }

  bool hasPendingForOrder(int orderId) {
    return _queue.any(
      (op) => op.type == 'update_delivery' && parseInt(op.payload['order_id']) == orderId,
    );
  }

  bool hasPendingForReturn(int returnId) {
    return _queue.any(
      (op) => op.type == 'confirm_return' && parseInt(op.payload['return_id']) == returnId,
    );
  }

  Future<OfflineOperation> enqueueDeliveryUpdate(Map<String, dynamic> payload) async {
    final opId = (payload['operation_id']?.toString().trim().isNotEmpty == true)
        ? payload['operation_id'].toString().trim()
        : generateOperationId('del');

    // Prevent duplicate enqueue with same operationId
    final existingIndex = _queue.indexWhere((o) => o.operationId == opId);
    if (existingIndex != -1) {
      return _queue[existingIndex];
    }

    final enrichedPayload = Map<String, dynamic>.from(payload)..['operation_id'] = opId;
    final op = OfflineOperation(
      operationId: opId,
      type: 'update_delivery',
      payload: enrichedPayload,
      createdAt: DateTime.now(),
    );
    _queue.add(op);
    await _persist();
    notifyListeners();
    return op;
  }

  Future<OfflineOperation> enqueueConfirmReturn(int returnId, {String? operationId}) async {
    final opId = (operationId != null && operationId.trim().isNotEmpty)
        ? operationId.trim()
        : generateOperationId('ret');

    final existingIndex = _queue.indexWhere(
      (o) =>
          o.operationId == opId ||
          (o.type == 'confirm_return' && parseInt(o.payload['return_id']) == returnId),
    );
    if (existingIndex != -1) {
      return _queue[existingIndex];
    }

    final op = OfflineOperation(
      operationId: opId,
      type: 'confirm_return',
      payload: {
        'return_id': returnId,
        'operation_id': opId,
      },
      createdAt: DateTime.now(),
    );
    _queue.add(op);
    await _persist();
    notifyListeners();
    return op;
  }

  Future<void> removeOperation(String operationId) async {
    _queue.removeWhere((op) => op.operationId == operationId);
    await _persist();
    notifyListeners();
  }

  /// Apply queued local updates on top of server orders so UI stays consistent until synced.
  List<DriverOrder> overlayOnOrders(List<DriverOrder> orders) {
    if (_queue.isEmpty) return orders;
    final deliveryOps = _queue.where((op) => op.type == 'update_delivery').toList();
    if (deliveryOps.isEmpty) return orders;

    return orders.map((order) {
      DriverOrder current = order;
      for (final op in deliveryOps) {
        if (parseInt(op.payload['order_id']) == order.id) {
          final rawStatus = (op.payload['delivery_status'] ?? '').toString();
          final mappedStatus = rawStatus == 'تم التوصيل'
              ? 'تم التسليم'
              : rawStatus == 'فشل'
                  ? 'فشل التسليم'
                  : rawStatus;
          final collected = parseDouble(op.payload['cash_collected']) +
              parseDouble(op.payload['wallet_collected']);
          current = current.copyWith(
            status: mappedStatus.isNotEmpty ? mappedStatus : current.status,
            actualCollected: collected > 0 ? collected : current.actualCollected,
            deliveryNotes: op.payload['notes']?.toString(),
            hasPendingSync: true,
          );
        }
      }
      return current;
    }).toList();
  }

  List<ReturnRequest> overlayOnReturns(List<ReturnRequest> returns) {
    if (_queue.isEmpty) return returns;
    final returnIds = _queue
        .where((op) => op.type == 'confirm_return')
        .map((op) => parseInt(op.payload['return_id']))
        .toSet();
    if (returnIds.isEmpty) return returns;

    return returns.map((r) {
      if (returnIds.contains(r.id)) {
        return r.copyWith(status: 'pending_sync', hasPendingSync: true);
      }
      return r;
    }).toList();
  }

  /// FIFO synchronization with atomic X-Offline-Operation-Id header & 409/idempotency safety.
  Future<SyncRunResult> syncAllFifo() async {
    if (_isSyncing || _queue.isEmpty) {
      return SyncRunResult(syncedCount: 0, failedCount: 0, remainingCount: _queue.length);
    }

    _isSyncing = true;
    notifyListeners();

    int synced = 0;
    int failed = 0;

    try {
      // Process strictly in FIFO order; stop on network drop to preserve order
      while (_queue.isNotEmpty) {
        final op = _queue.first;
        final endpoint = op.type == 'confirm_return'
            ? '/driver/confirm-return'
            : '/driver/update-delivery';

        try {
          await apiClient.post(
            endpoint,
            op.payload,
            operationId: op.operationId,
          );
          _queue.removeAt(0);
          synced++;
          await _persist();
          notifyListeners();
        } on ApiException catch (e) {
          // 409 Conflict means the order/return was already finalized on the server
          if (e.statusCode == 409) {
            _queue.removeAt(0);
            synced++;
            await _persist();
            notifyListeners();
            continue;
          }
          // Network or timeout error: keep in queue and stop FIFO loop until connection stabilizes
          _queue[0] = op.copyWith(
            retryCount: op.retryCount + 1,
            lastError: e.message,
          );
          failed++;
          await _persist();
          notifyListeners();
          break;
        } catch (e) {
          _queue[0] = op.copyWith(
            retryCount: op.retryCount + 1,
            lastError: e.toString(),
          );
          failed++;
          await _persist();
          notifyListeners();
          break;
        }
      }
    } finally {
      _isSyncing = false;
      notifyListeners();
    }

    return SyncRunResult(
      syncedCount: synced,
      failedCount: failed,
      remainingCount: _queue.length,
    );
  }
}
