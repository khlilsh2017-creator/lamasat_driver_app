import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/driver_models.dart';
import 'api_client.dart';

class SyncRunResult {
  final int syncedCount;
  final int failedCount;
  final int permanentFailedCount;
  final int remainingCount;

  const SyncRunResult({
    required this.syncedCount,
    required this.failedCount,
    this.permanentFailedCount = 0,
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
  List<OfflineOperation> get permanentFailures =>
      List.unmodifiable(_queue.where((o) => o.isPermanentFailure));
  List<OfflineOperation> get actionableOperations =>
      List.unmodifiable(_queue.where((o) => !o.isPermanentFailure));

  int get pendingCount => _queue.length;
  int get actionableCount => _queue.where((o) => !o.isPermanentFailure).length;
  int get permanentFailureCount => _queue.where((o) => o.isPermanentFailure).length;
  bool get hasPendingOperations => _queue.isNotEmpty;
  bool get hasActionableOperations => _queue.any((o) => !o.isPermanentFailure);
  bool get isSyncing => _isSyncing;

  static String generateOperationId(String prefix) {
    final rand = Random.secure();
    final bytes = List<int>.generate(8, (_) => rand.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${prefix}_${DateTime.now().millisecondsSinceEpoch}_$hex';
  }

  static bool _isTransientApiError(ApiException e) {
    final code = e.statusCode;
    return e.isNetworkError ||
        e.isTimeout ||
        code == null ||
        code >= 500 ||
        code == 408 ||
        code == 429;
  }

  static bool _isPermanentLogicalError(ApiException e) {
    final code = e.statusCode;
    return code == 400 || code == 403 || code == 404 || code == 422;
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

  Future<OfflineOperation> enqueueDeliveryUpdate(Map<String, dynamic> payload) async {
    final opId = (payload['operation_id']?.toString().trim().isNotEmpty == true)
        ? payload['operation_id'].toString().trim()
        : generateOperationId('del');

    final existingIndex = _queue.indexWhere((o) => o.operationId == opId);
    if (existingIndex != -1) return _queue[existingIndex];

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
    if (existingIndex != -1) return _queue[existingIndex];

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

  Future<OfflineOperation> enqueueAddNote(int orderId, String note, {String? operationId}) async {
    final opId = (operationId != null && operationId.trim().isNotEmpty)
        ? operationId.trim()
        : generateOperationId('note');

    final op = OfflineOperation(
      operationId: opId,
      type: 'add_note',
      payload: {
        'order_id': orderId,
        'note': note.trim(),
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

  Future<void> retryPermanentOperation(String operationId) async {
    final idx = _queue.indexWhere((op) => op.operationId == operationId);
    if (idx == -1) return;
    _queue[idx] = _queue[idx].copyWith(
      isPermanentFailure: false,
      clearLastError: true,
    );
    await _persist();
    notifyListeners();
  }

  List<DriverOrder> overlayOnOrders(List<DriverOrder> orders) {
    if (_queue.isEmpty) return orders;

    return orders.map((order) {
      DriverOrder current = order;
      for (final op in _queue) {
        if (op.isPermanentFailure) continue;
        if (op.type == 'update_delivery' && parseInt(op.payload['order_id']) == order.id) {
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
        } else if (op.type == 'add_note' && parseInt(op.payload['order_id']) == order.id) {
          final note = (op.payload['note'] ?? '').toString().trim();
          if (note.isNotEmpty) {
            current = current.copyWith(
              deliveryNotes: note,
              hasPendingSync: true,
            );
          }
        }
      }
      return current;
    }).toList();
  }

  List<ReturnRequest> overlayOnReturns(List<ReturnRequest> returns) {
    if (_queue.isEmpty) return returns;
    final returnIds = _queue
        .where((op) => !op.isPermanentFailure && op.type == 'confirm_return')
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

  Future<SyncRunResult> syncAllFifo({bool bypassCircuit = false}) async {
    if (_isSyncing || !hasActionableOperations) {
      return SyncRunResult(
        syncedCount: 0,
        failedCount: 0,
        permanentFailedCount: permanentFailureCount,
        remainingCount: _queue.length,
      );
    }

    _isSyncing = true;
    notifyListeners();

    int synced = 0;
    int failed = 0;
    int permFailed = 0;

    try {
      int index = 0;
      while (index < _queue.length) {
        final op = _queue[index];
        if (op.isPermanentFailure) {
          index++;
          continue;
        }

        final endpoint = op.type == 'confirm_return'
            ? '/driver/confirm-return'
            : op.type == 'add_note'
                ? '/driver/add-note'
                : '/driver/update-delivery';

        try {
          await apiClient.post(
            endpoint,
            op.payload,
            operationId: op.operationId,
            bypassCircuit: bypassCircuit,
          );
          _queue.removeAt(index);
          synced++;
          await _persist();
          notifyListeners();
        } on ApiException catch (e) {
          if (e.statusCode == 409) {
            // Already committed on server
            _queue.removeAt(index);
            synced++;
            await _persist();
            notifyListeners();
            continue;
          }

          if (_isTransientApiError(e)) {
            // Network/server outage -> keep in queue and stop batch until connection recovers
            _queue[index] = op.copyWith(
              retryCount: op.retryCount + 1,
              lastError: e.message,
            );
            failed++;
            await _persist();
            notifyListeners();
            break;
          }

          if (_isPermanentLogicalError(e)) {
            // Permanent logical rejection (400/403/404/422) -> mark and skip to prevent head-of-line blocking
            _queue[index] = op.copyWith(
              retryCount: op.retryCount + 1,
              lastError: e.message,
              isPermanentFailure: true,
            );
            permFailed++;
            index++;
            await _persist();
            notifyListeners();
            continue;
          }

          // Any other unexpected 4xx (e.g., 401 unauthorized): stop batch safely
          _queue[index] = op.copyWith(
            retryCount: op.retryCount + 1,
            lastError: e.message,
          );
          failed++;
          await _persist();
          notifyListeners();
          break;
        } catch (e) {
          _queue[index] = op.copyWith(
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
      permanentFailedCount: permFailed,
      remainingCount: _queue.length,
    );
  }
}
