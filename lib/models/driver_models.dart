import 'dart:convert';

double parseDouble(dynamic value, [double fallback = 0.0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  if (value is String) {
    final cleaned = value.trim().replaceAll(',', '');
    return double.tryParse(cleaned) ?? fallback;
  }
  return fallback;
}

int parseInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    final cleaned = value.trim();
    return int.tryParse(cleaned) ?? double.tryParse(cleaned)?.toInt() ?? fallback;
  }
  return fallback;
}

int? parseNullableInt(dynamic value) {
  if (value == null || value.toString().trim().isEmpty) return null;
  return parseInt(value);
}

class UserSession {
  final String token;
  final int id;
  final String username;
  final String name;
  final String role;

  const UserSession({
    required this.token,
    required this.id,
    required this.username,
    required this.name,
    required this.role,
  });

  String get displayName => name.trim().isNotEmpty ? name.trim() : username;

  Map<String, dynamic> toJson() => {
        'token': token,
        'id': id,
        'username': username,
        'name': name,
        'role': role,
      };

  factory UserSession.fromJson(Map<String, dynamic> json) => UserSession(
        token: (json['token'] ?? '').toString(),
        id: parseInt(json['id']),
        username: (json['username'] ?? '').toString(),
        name: (json['name'] ?? json['username'] ?? '').toString(),
        role: (json['role'] ?? 'driver').toString(),
      );
}

class OrderItem {
  final int id;
  final int? productId;
  final String productName;
  final double quantity;
  final double unitPrice;
  final double lineTotal;
  final int? variantId;
  final String? variantLabel;
  final String? saleMode;
  final String? barcode;
  final String? note;

  const OrderItem({
    required this.id,
    this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    this.variantId,
    this.variantLabel,
    this.saleMode,
    this.barcode,
    this.note,
  });

  String get uniquePrepKey => id > 0 ? id.toString() : '${productId ?? 0}_$productName';

  bool get isFullSet => (saleMode ?? '').trim().toLowerCase() == 'full_set';

  bool get hasVariantLabel => (variantLabel ?? '').trim().isNotEmpty;

  String get variantBadgeText =>
      hasVariantLabel ? variantLabel!.trim() : (isFullSet ? 'طقم كامل' : '');

  String get displayNameWithVariant =>
      variantBadgeText.isNotEmpty ? '$productName — [$variantBadgeText]' : productName;

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    final qty = parseDouble(json['quantity'] ?? json['item_quantity'], 1);
    final price = parseDouble(json['unit_price'] ?? json['item_unit_price'], 0);
    final total = parseDouble(
      json['line_total'] ?? json['item_line_total'],
      qty * price,
    );
    return OrderItem(
      id: parseInt(json['id'] ?? json['item_id']),
      productId: parseNullableInt(json['product_id'] ?? json['item_product_id']),
      productName: (json['product_name'] ?? json['item_product_name'] ?? json['catalog_name'] ?? 'منتج').toString(),
      quantity: qty,
      unitPrice: price,
      lineTotal: total,
      variantId: parseNullableInt(json['variant_id'] ?? json['item_variant_id']),
      variantLabel: json['variant_label']?.toString() ?? json['item_variant_label']?.toString(),
      saleMode: json['sale_mode']?.toString() ?? json['item_sale_mode']?.toString(),
      barcode: json['barcode']?.toString(),
      note: json['note']?.toString() ?? json['item_note']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'product_id': productId,
        'product_name': productName,
        'quantity': quantity,
        'unit_price': unitPrice,
        'line_total': lineTotal,
        'variant_id': variantId,
        'variant_label': variantLabel,
        'sale_mode': saleMode,
        'barcode': barcode,
        'note': note,
      };
}

class OrderModificationItem {
  final String type; // added, increased, decreased, removed
  final int? productId;
  final String productName;
  final double? oldQty;
  final double? newQty;
  final double? diff;

  const OrderModificationItem({
    required this.type,
    this.productId,
    required this.productName,
    this.oldQty,
    this.newQty,
    this.diff,
  });

  factory OrderModificationItem.fromJson(String type, Map<String, dynamic> json) {
    return OrderModificationItem(
      type: type,
      productId: parseNullableInt(json['product_id']),
      productName: (json['product_name'] ?? '').toString(),
      oldQty: json['old_qty'] != null ? parseDouble(json['old_qty']) : null,
      newQty: json['new_qty'] != null ? parseDouble(json['new_qty']) : null,
      diff: json['diff'] != null ? parseDouble(json['diff']) : null,
    );
  }
}

class OrderModifications {
  final bool hasChanges;
  final List<OrderModificationItem> added;
  final List<OrderModificationItem> increased;
  final List<OrderModificationItem> decreased;
  final List<OrderModificationItem> removed;

  const OrderModifications({
    required this.hasChanges,
    required this.added,
    required this.increased,
    required this.decreased,
    required this.removed,
  });

  OrderModificationItem? matchForItem(OrderItem item) {
    if (!hasChanges) return null;
    final pName = item.productName.trim();
    for (final list in [added, increased, decreased]) {
      for (final m in list) {
        if (item.productId != null && m.productId != null && item.productId == m.productId) {
          return m;
        }
        if (pName.isNotEmpty && m.productName.trim() == pName) {
          return m;
        }
      }
    }
    return null;
  }

  static OrderModifications? tryParse(dynamic raw) {
    if (raw == null) return null;
    Map<String, dynamic>? map;
    if (raw is Map<String, dynamic>) {
      map = raw;
    } else if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) map = decoded;
      } catch (_) {
        return null;
      }
    }
    if (map == null) return null;

    List<OrderModificationItem> parseList(String key) {
      final list = map![key];
      if (list is! List) return [];
      return list
          .whereType<Map>()
          .map((e) => OrderModificationItem.fromJson(key, Map<String, dynamic>.from(e)))
          .toList();
    }

    final added = parseList('added');
    final increased = parseList('increased');
    final decreased = parseList('decreased');
    final removed = parseList('removed');
    final hasChanges = map['has_changes'] == true ||
        added.isNotEmpty ||
        increased.isNotEmpty ||
        decreased.isNotEmpty ||
        removed.isNotEmpty;

    return OrderModifications(
      hasChanges: hasChanges,
      added: added,
      increased: increased,
      decreased: decreased,
      removed: removed,
    );
  }
}

class DriverOrder {
  final int id;
  final String? orderNumber;
  final String customerName;
  final String customerPhone;
  final String customerAddress;
  final String status;
  final String? prepStatus;
  final String? orderDate;
  final String? deliveryDate;
  final int? assignedDriverId;
  final String? driverName;
  final double totalAmount;
  final double deliveryFee;
  final String deliveryFeePayment;
  final String paymentMethod;
  final double? expectedCash;
  final double? prepaidPaid;
  final double actualCollected;
  final double discount;
  final String? discountType;
  final double cashPaid;
  final double walletPaid;
  final int? walletId;
  final bool isPrepaidFlag;
  final bool isMixedFlag;
  final dynamic actualPaymentDetails;
  final String? orderNote;
  final String? deliveryNotes;
  final List<String> orderImages;
  final dynamic orderModificationsRaw;
  final List<OrderItem> items;
  final bool hasPendingSync;

  const DriverOrder({
    required this.id,
    this.orderNumber,
    required this.customerName,
    required this.customerPhone,
    required this.customerAddress,
    required this.status,
    this.prepStatus,
    this.orderDate,
    this.deliveryDate,
    this.assignedDriverId,
    this.driverName,
    required this.totalAmount,
    required this.deliveryFee,
    required this.deliveryFeePayment,
    required this.paymentMethod,
    this.expectedCash,
    this.prepaidPaid,
    required this.actualCollected,
    required this.discount,
    this.discountType,
    required this.cashPaid,
    required this.walletPaid,
    this.walletId,
    required this.isPrepaidFlag,
    required this.isMixedFlag,
    this.actualPaymentDetails,
    this.orderNote,
    this.deliveryNotes,
    required this.orderImages,
    this.orderModificationsRaw,
    required this.items,
    this.hasPendingSync = false,
  });

  OrderModifications? get modifications => OrderModifications.tryParse(orderModificationsRaw);

  static String _extractImageEntry(dynamic item) {
    if (item == null) return '';
    if (item is String) return item.trim();
    if (item is Map) {
      final v = item['url'] ?? item['src'] ?? item['data'] ?? item['image'] ?? item['path'];
      return v == null ? '' : v.toString().trim();
    }
    return item.toString().trim();
  }

  static List<String> _parseImages(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw.map(_extractImageEntry).where((e) => e.isNotEmpty).toList();
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return [];
      if (trimmed.startsWith('data:image') ||
          trimmed.startsWith('http://') ||
          trimmed.startsWith('https://') ||
          trimmed.startsWith('/')) {
        return [trimmed];
      }
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is List) {
          return decoded.map(_extractImageEntry).where((e) => e.isNotEmpty).toList();
        }
        if (decoded is String && decoded.trim().isNotEmpty) {
          return [decoded.trim()];
        }
      } catch (_) {}
    }
    return [];
  }

  factory DriverOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final itemsList = <OrderItem>[];
    if (rawItems is List) {
      for (final item in rawItems) {
        if (item is Map) {
          itemsList.add(OrderItem.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    return DriverOrder(
      id: parseInt(json['id']),
      orderNumber: json['order_number']?.toString(),
      customerName: (json['customer_name'] ?? 'عميل').toString(),
      customerPhone: (json['customer_phone'] ?? '').toString(),
      customerAddress: (json['customer_address'] ?? '').toString(),
      status: (json['status'] ?? 'جديد').toString(),
      prepStatus: json['prep_status']?.toString(),
      orderDate: json['order_date']?.toString() ?? json['created_at']?.toString(),
      deliveryDate: json['delivery_date']?.toString(),
      assignedDriverId: parseNullableInt(json['assigned_driver_id']),
      driverName: json['driver_name']?.toString(),
      totalAmount: parseDouble(json['total_amount']),
      deliveryFee: parseDouble(json['delivery_fee']),
      deliveryFeePayment: (json['delivery_fee_payment'] ?? '').toString(),
      paymentMethod: (json['payment_method'] ?? 'نقدي').toString(),
      expectedCash: json['expected_cash'] != null ? parseDouble(json['expected_cash']) : null,
      prepaidPaid: json['prepaid_paid'] != null ? parseDouble(json['prepaid_paid']) : null,
      actualCollected: parseDouble(json['actual_collected']),
      discount: parseDouble(json['discount']),
      discountType: json['discount_type']?.toString(),
      cashPaid: parseDouble(json['cash_paid']),
      walletPaid: parseDouble(json['wallet_paid']),
      walletId: parseNullableInt(json['wallet_id']),
      isPrepaidFlag: json['is_prepaid'] == 1 || json['is_prepaid'] == true,
      isMixedFlag: json['is_mixed'] == 1 || json['is_mixed'] == true,
      actualPaymentDetails: json['actual_payment_details'],
      orderNote: json['notes']?.toString() ?? json['order_note']?.toString(),
      deliveryNotes: (json['driver_notes'] ?? json['driver_note'] ?? json['delivery_notes'])?.toString(),
      orderImages: _parseImages(json['order_images']),
      orderModificationsRaw: json['order_modifications'],
      items: itemsList,
      hasPendingSync: json['has_pending_sync'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'order_number': orderNumber,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'customer_address': customerAddress,
        'status': status,
        'prep_status': prepStatus,
        'order_date': orderDate,
        'delivery_date': deliveryDate,
        'assigned_driver_id': assignedDriverId,
        'driver_name': driverName,
        'total_amount': totalAmount,
        'delivery_fee': deliveryFee,
        'delivery_fee_payment': deliveryFeePayment,
        'payment_method': paymentMethod,
        'expected_cash': expectedCash,
        'prepaid_paid': prepaidPaid,
        'actual_collected': actualCollected,
        'discount': discount,
        'discount_type': discountType,
        'cash_paid': cashPaid,
        'wallet_paid': walletPaid,
        'wallet_id': walletId,
        'is_prepaid': isPrepaidFlag ? 1 : 0,
        'is_mixed': isMixedFlag ? 1 : 0,
        'actual_payment_details': actualPaymentDetails,
        'notes': orderNote,
        'delivery_notes': deliveryNotes,
        'order_images': orderImages,
        'order_modifications': orderModificationsRaw,
        'items': items.map((e) => e.toJson()).toList(),
        'has_pending_sync': hasPendingSync,
      };

  DriverOrder copyWith({
    String? status,
    String? prepStatus,
    double? actualCollected,
    String? deliveryNotes,
    List<OrderItem>? items,
    bool? hasPendingSync,
  }) {
    return DriverOrder(
      id: id,
      orderNumber: orderNumber,
      customerName: customerName,
      customerPhone: customerPhone,
      customerAddress: customerAddress,
      status: status ?? this.status,
      prepStatus: prepStatus ?? this.prepStatus,
      orderDate: orderDate,
      deliveryDate: deliveryDate,
      assignedDriverId: assignedDriverId,
      driverName: driverName,
      totalAmount: totalAmount,
      deliveryFee: deliveryFee,
      deliveryFeePayment: deliveryFeePayment,
      paymentMethod: paymentMethod,
      expectedCash: expectedCash,
      prepaidPaid: prepaidPaid,
      actualCollected: actualCollected ?? this.actualCollected,
      discount: discount,
      discountType: discountType,
      cashPaid: cashPaid,
      walletPaid: walletPaid,
      walletId: walletId,
      isPrepaidFlag: isPrepaidFlag,
      isMixedFlag: isMixedFlag,
      actualPaymentDetails: actualPaymentDetails,
      orderNote: orderNote,
      deliveryNotes: deliveryNotes ?? this.deliveryNotes,
      orderImages: orderImages,
      orderModificationsRaw: orderModificationsRaw,
      items: items ?? this.items,
      hasPendingSync: hasPendingSync ?? this.hasPendingSync,
    );
  }
}

class DriverAccount {
  final double balance;
  final int totalDeliveries;
  final double totalFees;
  final double totalCollected;
  final double totalPaidToShop;
  final String? lastSettlementDate;

  const DriverAccount({
    this.balance = 0,
    this.totalDeliveries = 0,
    this.totalFees = 0,
    this.totalCollected = 0,
    this.totalPaidToShop = 0,
    this.lastSettlementDate,
  });

  factory DriverAccount.fromJson(Map<String, dynamic> json) => DriverAccount(
        balance: parseDouble(json['balance']),
        totalDeliveries: parseInt(json['total_deliveries']),
        totalFees: parseDouble(json['total_fees']),
        totalCollected: parseDouble(json['total_collected']),
        totalPaidToShop: parseDouble(json['total_paid_to_shop']),
        lastSettlementDate: json['last_settlement_date']?.toString(),
      );

  DriverAccount copyWith({
    double? balance,
    int? totalDeliveries,
    double? totalFees,
    double? totalCollected,
    double? totalPaidToShop,
    String? lastSettlementDate,
  }) {
    return DriverAccount(
      balance: balance ?? this.balance,
      totalDeliveries: totalDeliveries ?? this.totalDeliveries,
      totalFees: totalFees ?? this.totalFees,
      totalCollected: totalCollected ?? this.totalCollected,
      totalPaidToShop: totalPaidToShop ?? this.totalPaidToShop,
      lastSettlementDate: lastSettlementDate ?? this.lastSettlementDate,
    );
  }

  Map<String, dynamic> toJson() => {
        'balance': balance,
        'total_deliveries': totalDeliveries,
        'total_fees': totalFees,
        'total_collected': totalCollected,
        'total_paid_to_shop': totalPaidToShop,
        'last_settlement_date': lastSettlementDate,
      };
}

class DriverSummary {
  final String period;
  final double totalFees;
  final double totalCollected;
  final int ordersCount;

  const DriverSummary({
    required this.period,
    required this.totalFees,
    required this.totalCollected,
    required this.ordersCount,
  });

  factory DriverSummary.fromJson(Map<String, dynamic> json) => DriverSummary(
        period: (json['period'] ?? 'week').toString(),
        totalFees: parseDouble(json['total_fees']),
        totalCollected: parseDouble(json['total_collected']),
        ordersCount: parseInt(json['orders_count']),
      );

  Map<String, dynamic> toJson() => {
        'period': period,
        'total_fees': totalFees,
        'total_collected': totalCollected,
        'orders_count': ordersCount,
      };
}

class ReturnItem {
  final int id;
  final int? productId;
  final String productName;
  final double quantity;
  final double unitPrice;
  final double refundAmount;

  const ReturnItem({
    required this.id,
    this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.refundAmount,
  });

  factory ReturnItem.fromJson(Map<String, dynamic> json) {
    final qty = parseDouble(json['quantity'], 1);
    final price = parseDouble(json['unit_price']);
    return ReturnItem(
      id: parseInt(json['id']),
      productId: parseNullableInt(json['product_id']),
      productName: (json['product_name'] ?? 'منتج').toString(),
      quantity: qty,
      unitPrice: price,
      refundAmount: parseDouble(json['refund_amount'], qty * price),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'product_id': productId,
        'product_name': productName,
        'quantity': quantity,
        'unit_price': unitPrice,
        'refund_amount': refundAmount,
      };
}

class ReturnRequest {
  final int id;
  final int orderId;
  final String customerName;
  final String customerPhone;
  final String customerAddress;
  final String status;
  final String? reason;
  final double totalRefund;
  final double returnFee;
  final String? returnFeeType;
  final String? createdAt;
  final List<ReturnItem> items;
  final bool hasPendingSync;

  const ReturnRequest({
    required this.id,
    required this.orderId,
    required this.customerName,
    required this.customerPhone,
    required this.customerAddress,
    required this.status,
    this.reason,
    required this.totalRefund,
    required this.returnFee,
    this.returnFeeType,
    this.createdAt,
    required this.items,
    this.hasPendingSync = false,
  });

  factory ReturnRequest.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final itemsList = <ReturnItem>[];
    if (rawItems is List) {
      for (final item in rawItems) {
        if (item is Map) {
          itemsList.add(ReturnItem.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return ReturnRequest(
      id: parseInt(json['id']),
      orderId: parseInt(json['order_id']),
      customerName: (json['customer_name'] ?? 'عميل').toString(),
      customerPhone: (json['customer_phone'] ?? '').toString(),
      customerAddress: (json['customer_address'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      reason: json['reason']?.toString(),
      totalRefund: parseDouble(json['total_refund'] ?? json['refund_amount']),
      returnFee: parseDouble(json['return_fee'] ?? json['delivery_fee_return']),
      returnFeeType: json['return_fee_type']?.toString(),
      createdAt: json['created_at']?.toString(),
      items: itemsList,
      hasPendingSync: json['has_pending_sync'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'order_id': orderId,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'customer_address': customerAddress,
        'status': status,
        'reason': reason,
        'total_refund': totalRefund,
        'return_fee': returnFee,
        'return_fee_type': returnFeeType,
        'created_at': createdAt,
        'items': items.map((e) => e.toJson()).toList(),
        'has_pending_sync': hasPendingSync,
      };

  ReturnRequest copyWith({String? status, bool? hasPendingSync}) {
    return ReturnRequest(
      id: id,
      orderId: orderId,
      customerName: customerName,
      customerPhone: customerPhone,
      customerAddress: customerAddress,
      status: status ?? this.status,
      reason: reason,
      totalRefund: totalRefund,
      returnFee: returnFee,
      returnFeeType: returnFeeType,
      createdAt: createdAt,
      items: items,
      hasPendingSync: hasPendingSync ?? this.hasPendingSync,
    );
  }
}

class WalletModel {
  final int id;
  final String name;
  final int? currencyId;
  final int usageCount;

  const WalletModel({
    required this.id,
    required this.name,
    this.currencyId,
    this.usageCount = 0,
  });

  factory WalletModel.fromJson(Map<String, dynamic> json) => WalletModel(
        id: parseInt(json['id']),
        name: (json['name'] ?? 'محفظة').toString(),
        currencyId: parseNullableInt(json['currency_id']),
        usageCount: parseInt(json['usage_count']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'currency_id': currencyId,
        'usage_count': usageCount,
      };
}

class CurrencyModel {
  final int id;
  final String code;
  final String name;
  final bool isBase;
  final double rateToBase;

  const CurrencyModel({
    required this.id,
    required this.code,
    required this.name,
    required this.isBase,
    required this.rateToBase,
  });

  factory CurrencyModel.fromJson(Map<String, dynamic> json) => CurrencyModel(
        id: parseInt(json['id'], 1),
        code: (json['code'] ?? 'YER').toString(),
        name: (json['name'] ?? 'ريال يمني').toString(),
        isBase: json['is_base'] == 1 || json['is_base'] == true,
        rateToBase: parseDouble(json['rate_to_base'], 1.0) <= 0
            ? 1.0
            : parseDouble(json['rate_to_base'], 1.0),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'is_base': isBase ? 1 : 0,
        'rate_to_base': rateToBase,
      };

  static const CurrencyModel fallbackBase = CurrencyModel(
    id: 1,
    code: 'YER',
    name: 'ريال يمني',
    isBase: true,
    rateToBase: 1.0,
  );
}

class OfflineOperation {
  final String operationId;
  final String type; // 'update_delivery' | 'confirm_return' | 'add_note'
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final int retryCount;
  final String? lastError;
  final bool isPermanentFailure;

  const OfflineOperation({
    required this.operationId,
    required this.type,
    required this.payload,
    required this.createdAt,
    this.retryCount = 0,
    this.lastError,
    this.isPermanentFailure = false,
  });

  factory OfflineOperation.fromJson(Map<String, dynamic> json) => OfflineOperation(
        operationId: (json['operation_id'] ?? '').toString(),
        type: (json['type'] ?? 'update_delivery').toString(),
        payload: Map<String, dynamic>.from(json['payload'] ?? {}),
        createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ?? DateTime.now(),
        retryCount: parseInt(json['retry_count']),
        lastError: json['last_error']?.toString(),
        isPermanentFailure: json['is_permanent_failure'] == true,
      );

  Map<String, dynamic> toJson() => {
        'operation_id': operationId,
        'type': type,
        'payload': payload,
        'created_at': createdAt.toIso8601String(),
        'retry_count': retryCount,
        'last_error': lastError,
        'is_permanent_failure': isPermanentFailure,
      };

  OfflineOperation copyWith({
    int? retryCount,
    String? lastError,
    bool clearLastError = false,
    bool? isPermanentFailure,
  }) =>
      OfflineOperation(
        operationId: operationId,
        type: type,
        payload: payload,
        createdAt: createdAt,
        retryCount: retryCount ?? this.retryCount,
        lastError: clearLastError ? null : (lastError ?? this.lastError),
        isPermanentFailure: isPermanentFailure ?? this.isPermanentFailure,
      );
}

class StorePendingAlert {
  final int id;
  final int storeOrderId;
  final String customerName;
  final String phone;
  final String address;
  final String region;
  final double totalAmount;
  final String paymentMethod;
  final int itemsCount;
  final String createdAt;
  final bool needsStaffReview;
  final String notice;

  const StorePendingAlert({
    required this.id,
    required this.storeOrderId,
    required this.customerName,
    this.phone = '',
    this.address = '',
    this.region = '',
    this.totalAmount = 0,
    this.paymentMethod = 'cash',
    this.itemsCount = 0,
    this.createdAt = '',
    this.needsStaffReview = true,
    this.notice = '',
  });

  factory StorePendingAlert.fromJson(Map<String, dynamic> json) {
    return StorePendingAlert(
      id: parseInt(json['id']),
      storeOrderId: parseInt(json['store_order_id'] ?? json['id']),
      customerName: (json['customer_name'] ?? 'عميل المتجر').toString(),
      phone: (json['phone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      region: (json['region'] ?? '').toString(),
      totalAmount: parseDouble(json['total_amount']),
      paymentMethod: (json['payment_method'] ?? 'cash').toString(),
      itemsCount: parseInt(json['items_count']),
      createdAt: (json['created_at'] ?? '').toString(),
      needsStaffReview: json['needs_staff_review'] != false,
      notice: (json['notice'] ?? '').toString(),
    );
  }
}
