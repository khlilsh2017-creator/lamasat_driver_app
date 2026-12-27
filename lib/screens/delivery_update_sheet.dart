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
        initialStatus: initialStatus,
      ),
    );
  }

  @override
  State<DeliveryUpdateSheet> createState() => _DeliveryUpdateSheetState();
}

class _DeliveryUpdateSheetState extends State<DeliveryUpdateSheet> {
  late String _status;
  late String _paymentMethod;
  late double _dueAmount;
  late int _cashCurrencyId;
  late int _walletCurrencyId;
  int? _selectedWalletId;
  final _cashCtrl = TextEditingController();
  final _walletCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _isSubmitting = false;
  String? _validationError;

  List<CurrencyModel> get _currencies => widget.controller.currencies;
  List<WalletModel> get _wallets => widget.controller.wallets;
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
    _status = widget.initialStatus;
    _dueAmount = FinancialUtils.getOrderDueAmount(widget.order);
    _cashCurrencyId = _baseCurrency.id;
    _walletCurrencyId = _baseCurrency.id;

    final rawMethod = widget.order.paymentMethod;
    if (rawMethod.contains('محفظة')) {
      _paymentMethod = 'محفظة';
    } else if (rawMethod.contains('مختلط')) {
      _paymentMethod = 'نقدي';
    } else {
      _paymentMethod = 'نقدي';
    }

    if (widget.order.walletId != null && _wallets.any((w) => w.id == widget.order.walletId)) {
      _selectedWalletId = widget.order.walletId;
    } else if (_wallets.isNotEmpty) {
      _selectedWalletId = _wallets.first.id;
    }

    _notesCtrl.text = widget.order.deliveryNotes ?? '';
    _prefillAmounts();
  }

  void _prefillAmounts() {
    if (_dueAmount <= 0) {
      _cashCtrl.text = '0';
      _walletCtrl.text = '0';
      return;
    }
    final baseRate = _baseCurrency.rateToBase;
    final dueBase = _dueAmount * baseRate;

    if (_paymentMethod == 'نقدي') {
      final cashRate = _currencyById(_cashCurrencyId).rateToBase;
      final amt = cashRate > 0 ? dueBase / cashRate : dueBase;
      _cashCtrl.text = _fmtNum(amt);
      _walletCtrl.text = '0';
    } else if (_paymentMethod == 'محفظة') {
      final walletRate = _currencyById(_walletCurrencyId).rateToBase;
      final amt = walletRate > 0 ? dueBase / walletRate : dueBase;
      _cashCtrl.text = '0';
      _walletCtrl.text = _fmtNum(amt);
    } else {
      // مختلط: املأ النقدي بالمتبقي تلقائياً
      final walletVal = double.tryParse(_walletCtrl.text.trim()) ?? 0;
      final walletBase = walletVal * _currencyById(_walletCurrencyId).rateToBase;
      final remainingBase = (dueBase - walletBase).clamp(0.0, double.infinity);
      final cashRate = _currencyById(_cashCurrencyId).rateToBase;
      _cashCtrl.text = _fmtNum(cashRate > 0 ? remainingBase / cashRate : remainingBase);
    }
  }

  String _fmtNum(double v) {
    if ((v - v.roundToDouble()).abs() < 0.01) return v.round().toString();
    return v.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _walletCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _validationError = null);

    double cashCollected = 0;
    double walletCollected = 0;
    String methodToSend = widget.order.paymentMethod;
    int? walletIdToSend;

    if (_status == 'تم التوصيل') {
      if (_dueAmount > 0) {
        methodToSend = _paymentMethod;
        cashCollected = _paymentMethod == 'محفظة' ? 0 : (double.tryParse(_cashCtrl.text.trim()) ?? 0);
        walletCollected = _paymentMethod == 'نقدي' ? 0 : (double.tryParse(_walletCtrl.text.trim()) ?? 0);

        final cashRate = _currencyById(_cashCurrencyId).rateToBase;
        final walletRate = _currencyById(_walletCurrencyId).rateToBase;
        final baseRate = _baseCurrency.rateToBase;

        final totalBaseCollected = (cashCollected * cashRate) + (walletCollected * walletRate);
        final dueBase = _dueAmount * baseRate;

        if (totalBaseCollected <= 0) {
          setState(() => _validationError = 'يرجى إدخال المبلغ المحصّل');
          return;
        }

        if ((totalBaseCollected - dueBase).abs() > 0.5) {
          final ratio = dueBase / totalBaseCollected;
          cashCollected = cashCollected * ratio;
          walletCollected = walletCollected * ratio;
        }

        if ((_paymentMethod == 'محفظة' || _paymentMethod == 'مختلط') && walletCollected > 0) {
          if (_selectedWalletId == null) {
            setState(() => _validationError = 'يجب اختيار المحفظة الإلكترونية');
            return;
          }
          walletIdToSend = _selectedWalletId;
        }
      } else {
        cashCollected = 0;
        walletCollected = 0;
        walletIdToSend = null;
      }
    }

    setState(() => _isSubmitting = true);
    final res = await widget.controller.submitDeliveryUpdate(
      order: widget.order,
      deliveryStatus: _status,
      paymentMethod: methodToSend,
      cashCollected: cashCollected,
      walletCollected: walletCollected,
      walletId: walletIdToSend,
      cashCurrencyId: _cashCurrencyId,
      walletCurrencyId: _walletCurrencyId,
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
                      const Text('المبلغ المطلوب تحصيله:', style: TextStyle(fontWeight: FontWeight.w600)),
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
                ButtonSegment(value: 'قيد التوصيل', label: Text('قيد التوصيل')),
                ButtonSegment(value: 'تم التوصيل', label: Text('تم التوصيل')),
                ButtonSegment(value: 'فشل', label: Text('فشل')),
              ],
              selected: {_status},
              onSelectionChanged: (s) => setState(() => _status = s.first),
            ),
            if (_status == 'تم التوصيل' && _dueAmount > 0) ...[
              const SizedBox(height: 16),
              Text('طريقة التحصيل', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'نقدي', label: Text('نقدي')),
                  ButtonSegment(value: 'محفظة', label: Text('محفظة')),
                  ButtonSegment(value: 'مختلط', label: Text('مختلط')),
                ],
                selected: {_paymentMethod},
                onSelectionChanged: (s) {
                  setState(() {
                    _paymentMethod = s.first;
                    _prefillAmounts();
                  });
                },
              ),
              if (_paymentMethod == 'نقدي' || _paymentMethod == 'مختلط') ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _cashCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'المبلغ النقدي',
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
                              _prefillAmounts();
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
              if (_paymentMethod == 'محفظة' || _paymentMethod == 'مختلط') ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _walletCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) {
                          if (_paymentMethod == 'مختلط') {
                            setState(_prefillAmounts);
                          }
                        },
                        decoration: const InputDecoration(
                          labelText: 'مبلغ المحفظة',
                          prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<int>(
                        value: _walletCurrencyId,
                        decoration: const InputDecoration(labelText: 'العملة'),
                        items: _currencies
                            .map((c) => DropdownMenuItem(value: c.id, child: Text(c.code)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _walletCurrencyId = v;
                              _prefillAmounts();
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _selectedWalletId,
                  decoration: const InputDecoration(
                    labelText: 'اختر المحفظة الإلكترونية',
                    prefixIcon: Icon(Icons.wallet_rounded),
                  ),
                  items: _wallets
                      .map((w) => DropdownMenuItem(value: w.id, child: Text(w.name)))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedWalletId = v),
                ),
              ],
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
              onPressed: _isSubmitting ? null : _submit,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(_isSubmitting ? 'جاري الحفظ...' : 'تأكيد وحفظ التحديث'),
            ),
          ],
        ),
      ),
    );
  }
}
