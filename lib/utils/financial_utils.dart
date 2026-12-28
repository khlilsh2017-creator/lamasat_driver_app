import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/driver_models.dart';

class FinancialUtils {
  static const Set<String> finalStatuses = {
    'تم التسليم',
    'تم التوصيل',
    'مكتمل',
    'فشل',
    'فشل التسليم',
    'فشل التوصيل',
    'مرتجع',
    'مرتجع جزئي',
    'مرتجع كلي',
    'ملغي',
  };

  static bool isFinalStatus(String status) => finalStatuses.contains(status.trim());

  static bool isDeliveredStatus(String status) {
    final s = status.trim();
    return s == 'تم التسليم' || s == 'تم التوصيل' || s == 'مكتمل';
  }

  static bool isActivePendingOrder(DriverOrder order) => !isFinalStatus(order.status);

  static bool isPrepaidOrder(DriverOrder order) {
    final method = order.paymentMethod;
    if (order.isPrepaidFlag && !method.contains('مختلط')) return true;
    return method.contains('مدفوع مسبقاً') && !method.contains('مختلط');
  }

  static bool isMixedOrder(DriverOrder order) {
    return order.isMixedFlag || order.paymentMethod.contains('مختلط');
  }

  static double getDeliveryFeeDue(DriverOrder order) {
    final payment = order.deliveryFeePayment.trim();
    return payment == 'عند الاستلام' ? (order.deliveryFee > 0 ? order.deliveryFee : 0.0) : 0.0;
  }

  static Map<String, dynamic>? _parsePaymentDetails(dynamic raw) {
    if (raw == null) return null;
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return null;
  }

  static double getOrderPrepaidAmount(DriverOrder order) {
    if (isPrepaidOrder(order)) {
      return order.totalAmount > 0 ? order.totalAmount : 0.0;
    }
    if (!isMixedOrder(order)) return 0.0;

    if (order.prepaidPaid != null && order.prepaidPaid! > 0) {
      return order.prepaidPaid!;
    }
    final det = _parsePaymentDetails(order.actualPaymentDetails);
    if (det != null) {
      final walletBase = parseDouble(det['wallet_amount_base']);
      if (walletBase > 0) return walletBase;
      final walletAmt = parseDouble(det['wallet_amount']);
      if (walletAmt > 0) {
        final rate = parseDouble(det['wallet_exchange_rate'], 1.0);
        return walletAmt * (rate > 0 ? rate : 1.0);
      }
    }
    if (order.walletPaid > 0) return order.walletPaid;
    return 0.0;
  }

  static double getOrderDueAmount(DriverOrder order) {
    // المدفوع مسبقاً لا يُطلب من المندوب قيمة المنتجات، لكن رسوم التوصيل تبقى مستحقة إن كانت «عند الاستلام».
    if (isPrepaidOrder(order)) {
      return getDeliveryFeeDue(order);
    }

    if (order.expectedCash != null) {
      final exp = order.expectedCash! > 0 ? order.expectedCash! : 0.0;
      if (!isMixedOrder(order) || exp > 0) {
        return exp;
      }
    }

    if (isMixedOrder(order)) {
      final det = _parsePaymentDetails(order.actualPaymentDetails);
      if (det != null) {
        final cashBase = parseDouble(det['cash_amount_base']);
        if (cashBase > 0) return cashBase + getDeliveryFeeDue(order);
        final cashAmt = parseDouble(det['cash_amount']);
        if (cashAmt > 0) {
          final rate = parseDouble(det['cash_exchange_rate'], 1.0);
          return cashAmt * (rate > 0 ? rate : 1.0) + getDeliveryFeeDue(order);
        }
      }
      final pre = getOrderPrepaidAmount(order);
      final tot = order.totalAmount > 0 ? order.totalAmount : 0.0;
      if (pre > 0 && tot > pre) {
        return (tot - pre) + getDeliveryFeeDue(order);
      }
    }

    return (order.totalAmount > 0 ? order.totalAmount : 0.0) + getDeliveryFeeDue(order);
  }

  static String formatAmount(double amount, {String suffix = 'ر.ي'}) {
    final rounded = (amount - amount.roundToDouble()).abs() < 0.01
        ? NumberFormat('#,##0', 'en_US').format(amount.round())
        : NumberFormat('#,##0.##', 'en_US').format(amount);
    return suffix.isEmpty ? rounded : '$rounded $suffix';
  }

  static String formatQuantity(double qty) {
    if ((qty - qty.roundToDouble()).abs() < 0.001) {
      return qty.round().toString();
    }
    return qty.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }

  static Color statusColor(String status) {
    switch (status.trim()) {
      case 'تم التسليم':
      case 'تم التوصيل':
        return const Color(0xFF16A34A);
      case 'قيد التوصيل':
        return const Color(0xFF2563EB);
      case 'جاهز للتوصيل':
      case 'جاهز':
        return const Color(0xFF0D9488);
      case 'مُسند لمندوب':
      case 'جديد':
        return const Color(0xFFD97706);
      case 'فشل التسليم':
      case 'فشل':
      case 'ملغي':
        return const Color(0xFFDC2626);
      case 'مرتجع جزئي':
      case 'مرتجع كلي':
        return const Color(0xFF9333EA);
      default:
        return const Color(0xFF64748B);
    }
  }
}
