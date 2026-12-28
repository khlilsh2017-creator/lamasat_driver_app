import 'package:flutter/material.dart';
import '../models/connection_models.dart';
import '../services/api_client.dart';

class ConnectionSettingsSheet extends StatefulWidget {
  final ApiClient apiClient;

  const ConnectionSettingsSheet({super.key, required this.apiClient});

  static Future<void> show(BuildContext context, ApiClient apiClient) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ConnectionSettingsSheet(apiClient: apiClient),
    );
  }

  @override
  State<ConnectionSettingsSheet> createState() => _ConnectionSettingsSheetState();
}

class _ConnectionSettingsSheetState extends State<ConnectionSettingsSheet> {
  late ConnectionMode _selectedMode;
  late TextEditingController _lanCtrl;
  late TextEditingController _tunnelCtrl;
  bool _isScanning = false;
  bool _isSaving = false;
  int _scanProgress = 0;
  int _scanTotal = 254;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.apiClient.mode;
    _lanCtrl = TextEditingController(text: widget.apiClient.lanUrl);
    _tunnelCtrl = TextEditingController(text: widget.apiClient.tunnelUrl);
  }

  @override
  void dispose() {
    _lanCtrl.dispose();
    _tunnelCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanLan() async {
    setState(() {
      _isScanning = true;
      _scanProgress = 0;
      _statusMessage = 'جاري مسح الشبكة المحلية على المنفذ 3000...';
    });
    final res = await widget.apiClient.discoverAndSaveLan(
      onProgress: (scanned, total) {
        if (!mounted) return;
        setState(() {
          _scanProgress = scanned;
          _scanTotal = total;
        });
      },
    );
    if (!mounted) return;
    setState(() {
      _isScanning = false;
      if (res != null) {
        _lanCtrl.text = res.url;
        _statusMessage = 'تم اكتشاف السيرفر المحلي: ${res.url} (${res.latencyMs} مللي ثانية)';
      } else {
        _statusMessage = 'لم يتم العثور على سيرفر محلي في هذه الشبكة؛ سيتم الاعتماد على السحابي تلقائياً.';
      }
    });
  }

  Future<void> _saveAndTest() async {
    setState(() {
      _isSaving = true;
      _statusMessage = 'جاري فحص الاتصال...';
    });
    await widget.apiClient.updateSettings(
      mode: _selectedMode,
      lanUrl: _lanCtrl.text.trim(),
      tunnelUrl: _tunnelCtrl.text.trim(),
    );
    if (!mounted) return;
    final snap = widget.apiClient.snapshot;
    setState(() {
      _isSaving = false;
      if (snap.isOnline) {
        final ms = snap.lastLatencyMs != null ? ' (${snap.lastLatencyMs} ms)' : '';
        _statusMessage = 'متصل بنجاح عبر المسار: ${snap.activeRoute.arabicLabel}$ms';
      } else {
        _statusMessage = 'تعذر الوصول حالياً للسيرفر؛ سيعمل التطبيق بالوضع المحلي (Offline).';
      }
    });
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
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.router_rounded, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Text(
                  'إعدادات الاتصال والسيرفر',
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'في الوضع التلقائي، يقرأ التطبيق شبكة الـ Wi-Fi و IP الهاتف تلقائياً ويبحث عن السيرفر المحلي؛ إن وجده يتصل به فوراً، وإلا ينتقل تلقائياً إلى السحابي (Cloudflare).',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withAlpha(110),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    widget.apiClient.phoneLocalIp != null ? Icons.wifi_rounded : Icons.signal_cellular_alt_rounded,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.apiClient.phoneLocalIp != null
                          ? 'IP الهاتف: ${widget.apiClient.phoneLocalIp}  •  الشبكة: ${widget.apiClient.currentSubnet}.x'
                          : 'الشبكة الحالية: بيانات الجوال (سيتصل بالسحابي تلقائياً)',
                      style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('وضع الاتصال', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SegmentedButton<ConnectionMode>(
              segments: const [
                ButtonSegment(
                  value: ConnectionMode.auto,
                  label: Text('تلقائي'),
                  icon: Icon(Icons.auto_mode_rounded, size: 18),
                ),
                ButtonSegment(
                  value: ConnectionMode.lan,
                  label: Text('محلي'),
                  icon: Icon(Icons.wifi_rounded, size: 18),
                ),
                ButtonSegment(
                  value: ConnectionMode.tunnel,
                  label: Text('سحابي'),
                  icon: Icon(Icons.cloud_rounded, size: 18),
                ),
              ],
              selected: {_selectedMode},
              onSelectionChanged: (s) => setState(() => _selectedMode = s.first),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _lanCtrl,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'رابط السيرفر المحلي (LAN)',
                hintText: 'http://192.168.1.102:3000',
                prefixIcon: Icon(Icons.lan_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _tunnelCtrl,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'رابط قناة Cloudflare السحابي',
                hintText: 'https://cashier.ibnalmukhtar.com',
                prefixIcon: Icon(Icons.cloud_outlined),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _isScanning ? null : _scanLan,
              icon: _isScanning
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.radar_rounded),
              label: Text(
                _isScanning
                    ? 'جاري المسح ($_scanProgress / $_scanTotal)...'
                    : 'اكتشاف السيرفر المحلي تلقائياً على الشبكة',
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer.withAlpha(110),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _statusMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _isSaving ? null : _saveAndTest,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.check_circle_outline),
                    label: const Text('حفظ وفحص الاتصال'),
                  ),
                ),
                const SizedBox(width: 10),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('إغلاق'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
