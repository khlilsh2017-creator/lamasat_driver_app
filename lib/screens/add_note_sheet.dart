import 'package:flutter/material.dart';
import '../models/driver_models.dart';
import '../services/driver_controller.dart';

class AddNoteSheet extends StatefulWidget {
  final DriverController controller;
  final DriverOrder order;

  const AddNoteSheet({
    super.key,
    required this.controller,
    required this.order,
  });

  static Future<bool?> show(
    BuildContext context, {
    required DriverController controller,
    required DriverOrder order,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AddNoteSheet(controller: controller, order: order),
    );
  }

  @override
  State<AddNoteSheet> createState() => _AddNoteSheetState();
}

class _AddNoteSheetState extends State<AddNoteSheet> {
  final _noteCtrl = TextEditingController();
  bool _isSaving = false;

  static const List<String> _quickTemplates = [
    'الزبون طلب إنقاص صنف من الفاتورة',
    'الزبون لا يرد على الهاتف',
    'الزبون طلب التأجيل لوقت لاحق',
    'العنوان يحتاج تأكيد من العميل',
    'الزبون طلب استبدال صنف',
  ];

  @override
  void initState() {
    super.initState();
    _noteCtrl.text = widget.order.deliveryNotes ?? '';
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _noteCtrl.text.trim();
    if (text.isEmpty) return;

    setState(() => _isSaving = true);
    final res = await widget.controller.addDriverNote(order: widget.order, note: text);
    if (!mounted) return;
    setState(() => _isSaving = false);

    Navigator.of(context).pop(res.success);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success
            ? (res.queuedOffline ? const Color(0xFFD97706) : const Color(0xFF16A34A))
            : const Color(0xFFDC2626),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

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
            Row(
              children: [
                Icon(Icons.edit_note_rounded, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'إضافة ملاحظة للطلب #${widget.order.id}',
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'تظهر هذه الملاحظة للإدارة قبل إتمام التوصيل (مثلاً: نقص صنف أو تعديل مطلوب).',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _quickTemplates.map((tpl) {
                return ActionChip(
                  label: Text(tpl, style: const TextStyle(fontSize: 12)),
                  onPressed: () {
                    final current = _noteCtrl.text.trim();
                    _noteCtrl.text = current.isEmpty ? tpl : '$current — $tpl';
                    _noteCtrl.selection = TextSelection.fromPosition(
                      TextPosition(offset: _noteCtrl.text.length),
                    );
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              maxLines: 3,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'ملاحظة المندوب للإدارة',
                hintText: 'اكتب تفاصيل الملاحظة هنا...',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(_isSaving ? 'جاري الإرسال...' : 'حفظ وإرسال الملاحظة للإدارة'),
            ),
          ],
        ),
      ),
    );
  }
}
