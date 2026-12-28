import 'package:flutter/material.dart';
import '../models/driver_models.dart';
import '../services/driver_controller.dart';
import '../utils/financial_utils.dart';

class DeliveryUpdateSheet extends StatefulWidget {
  final DriverController controller;
  final DriverOrder order;
  final String initialStatus;

  const DeliveryUpdateSheet({
    super.key,
    required this.controller,
    required this.order,
    this.initialStatus = 'تم التوصيل',
  });

  static Future<bool?> show(
    BuildContext context, {
    required DriverController controller,
    required DriverOrder order,
    String initialStatus = 'تم التوصيل',
  }) {
    final safeStatus = initialStatus == 'فشل' ? 'فشل' : 'تم التوصيل';
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => DeliveryUpdateSheet(
        controller: controller,
        order: order,
        initialStatus: safeStatus,
      ),
    );
  }

  @override
  State<DeliveryUpdateSheet> createState() => _DeliveryUpdateSheetState();
}

class _DeliveryUpdateSheetState extends State<DeliveryUpdateSheet> {
  late String _status;
  late double _dueAmount;
  late int _cashCurrencyId;
  final _cashCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _isSubmitting = false;
  String? _validationError;

  List<CurrencyModel> get _currencies => widget.controller.currencies;
  CurrencyModel get _baseCurrency => widget.controller.baseCurrency;

  CurrencyModel _currencyById(int id) {
    for (final c in _currencies) {
      if (c.id == id) return c;
    }
    return _baseCurrency;
  }

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus == 'فشل' ? 'فشل' : 'تم التوصيل';
    _dueAmount = FinancialUtils.getOrderDueAmount(widget.order);
    _cashCurrencyId = _baseCurrency.id;
    _notesCtrl.text = widget.order.deliveryNotes ?? '';
    _prefillCashAmount();
  }

  void _prefillCashAmount() {
    if (_dueAmount <= 0) {
      _cashCtrl.text = '0';
      return;
    }
    final baseRate = _baseCurrency.rateToBase;
    final dueBase = _dueAmount * baseRate;
    final cashRate = _currencyById(_cashCurrencyId).rateToBase;
    final amt = cashRate > 0 ? dueBase / cashRate : dueBase;
    _cashCtrl.text = _fmtNum(amt);
  }

  String _fmtNum(double v) {
    if ((v - v.roundToDouble()).abs() < 0.01) return v.round().toString();
    return v.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _validationError = null);

    double cashCollected = 0;

    if (_status == 'تم التوصيل') {
      if (_dueAmount > 0) {
        cashCollected = double.tryParse(_cashCtrl.text.trim()) ?? 0;
        final cashRate = _currencyById(_cashCurrencyId).rateToBase;
        final baseRate = _baseCurrency.rateToBase;
        final totalBaseCollected = cashCollected * cashRate;
        final dueBase = _dueAmount * baseRate;

        if (totalBaseCollected <= 0) {
          setState(() => _validationError = 'يرجى إدخال المبلغ النقدي المحصّل');
          return;
        }

        if ((totalBaseCollected - dueBase).abs() > 0.5) {
          cashCollected = cashRate > 0 ? dueBase / cashRate : dueBase;
        }
      } else {
        cashCollected = 0;
      }
    }

    setState(() => _isSubmitting = true);
    final res = await widget.controller.submitDeliveryUpdate(
      order: widget.order,
      deliveryStatus: _status,
      paymentMethod: 'نقدي',
      cashCollected: cashCollected,
      walletCollected: 0,
      walletId: null,
      cashCurrencyId: _cashCurrencyId,
      walletCurrencyId: _baseCurrency.id,
      notes: _notesCtrl.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res.success) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor: res.queuedOffline ? const Color(0xFFD97706) : const Color(0xFF16A34A),
        ),
      );
    } else {
      setState(() => _validationError = res.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final prepaid = FinancialUtils.getOrderPrepaidAmount(widget.order);
    final deliveryFeeDue = FinancialUtils.getDeliveryFeeDue(widget.order);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'تحديث توصيل الطلب #${widget.order.id}',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              widget.order.customerName,
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withAlpha(90),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('المبلغ المطلوب تحصيله (نقدي):', style: TextStyle(fontWeight: FontWeight.w600)),
                      Text(
                        FinancialUtils.formatAmount(_dueAmount),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  if (prepaid > 0) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('مدفوع مسبقاً:', style: theme.textTheme.bodySmall),
                        Text(
                          FinancialUtils.formatAmount(prepaid),
                          style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                  if (deliveryFeeDue > 0) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('رسوم التوصيل (عند الاستلام):', style: theme.textTheme.bodySmall),
                        Text(
                          FinancialUtils.formatAmount(deliveryFeeDue),
                          style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text('حالة التوصيل', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'تم التوصيل',
                  label: Text('تم التوصيل'),
                  icon: Icon(Icons.check_circle_outline, size: 18),
                ),
                ButtonSegment(
                  value: 'فشل',
                  label: Text('فشل التوصيل'),
                  icon: Icon(Icons.cancel_outlined, size: 18),
                ),
              ],
              selected: {_status},
              onSelectionChanged: (s) => setState(() => _status = s.first),
            ),
            if (_status == 'تم التوصيل' && _dueAmount > 0) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _cashCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'المبلغ النقدي المحصّل',
                        prefixIcon: Icon(Icons.payments_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<int>(
                      value: _cashCurrencyId,
                      decoration: const InputDecoration(labelText: 'العملة'),
                      items: _currencies
                          .map((c) => DropdownMenuItem(value: c.id, child: Text(c.code)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _cashCurrencyId = v;
                            _prefillCashAmount();
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
            ] else if (_status == 'تم التوصيل' && _dueAmount <= 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A).withAlpha(24),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.verified_rounded, color: Color(0xFF16A34A)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'الطلب مدفوع مسبقاً بالكامل — لا يوجد مبلغ مطلوب تحصيله من العميل.',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'ملاحظات التوصيل (اختياري)',
                prefixIcon: Icon(Icons.note_alt_outlined),
              ),
            ),
            if (_validationError != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _validationError!,
                  style: TextStyle(
                    color: theme.colorScheme.onErrorContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _status == 'فشل' ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
              ),
              onPressed: _isSubmitting ? null : _submit,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Icon(_status == 'فشل' ? Icons.cancel_outlined : Icons.check_rounded),
              label: Text(
                _isSubmitting
                    ? 'جاري الحفظ...'
                    : (_status == 'فشل' ? 'تأكيد فشل التوصيل' : 'تأكيد تم التوصيل (نقدي)'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
