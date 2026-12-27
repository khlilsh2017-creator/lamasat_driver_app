import 'package:flutter/material.dart';
import '../models/connection_models.dart';
import '../services/driver_controller.dart';
import 'connection_settings_sheet.dart';

class LoginScreen extends StatefulWidget {
  final DriverController controller;

  const LoginScreen({super.key, required this.controller});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _serverCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _showServerField = false;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _serverCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    final res = await widget.controller.login(
      username: _usernameCtrl.text.trim(),
      password: _passwordCtrl.text,
      customServerUrl: _showServerField ? _serverCtrl.text.trim() : null,
    );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      if (!res.success) {
        _errorText = res.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final api = widget.controller.apiClient;
    final route = api.activeRoute;
    final routeColor = route == ActiveRoute.lan
        ? const Color(0xFF16A34A)
        : route == ActiveRoute.tunnel
            ? const Color(0xFF2563EB)
            : const Color(0xFFDC2626);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 82,
                    height: 82,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.local_shipping_rounded,
                      size: 42,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  Text(
                    'مندوبي - لمسات منزلية',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'تطبيق مندوبي التوصيل المتصل بالسيرفر المحلي والسحابي',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => ConnectionSettingsSheet.show(context, api),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: routeColor.withAlpha(24),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: routeColor.withAlpha(90)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.circle, size: 10, color: routeColor),
                            const SizedBox(width: 8),
                            Text(
                              '${route.arabicLabel} • ${api.mode.arabicLabel}',
                              style: TextStyle(
                                color: routeColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(Icons.tune_rounded, size: 16, color: routeColor),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _usernameCtrl,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'اسم المستخدم',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty) ? 'يرجى إدخال اسم المستخدم' : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _passwordCtrl,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                labelText: 'كلمة المرور',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () =>
                                      setState(() => _obscurePassword = !_obscurePassword),
                                ),
                              ),
                              validator: (v) =>
                                  (v == null || v.isEmpty) ? 'يرجى إدخال كلمة المرور' : null,
                            ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton.icon(
                                onPressed: () => setState(() => _showServerField = !_showServerField),
                                icon: Icon(
                                  _showServerField ? Icons.expand_less : Icons.dns_outlined,
                                  size: 18,
                                ),
                                label: const Text('تخصيص رابط السيرفر (اختياري)'),
                              ),
                            ),
                            if (_showServerField) ...[
                              TextFormField(
                                controller: _serverCtrl,
                                textDirection: TextDirection.ltr,
                                keyboardType: TextInputType.url,
                                decoration: InputDecoration(
                                  labelText: 'رابط السيرفر (محلي أو سحابي)',
                                  hintText: api.activeBaseUrl,
                                  helperText: 'يبقى وضع الاتصال تلقائياً بعد الدخول',
                                  prefixIcon: const Icon(Icons.link_rounded),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_errorText != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.errorContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _errorText!,
                                  style: TextStyle(
                                    color: theme.colorScheme.onErrorContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                            FilledButton.icon(
                              onPressed: _isSubmitting ? null : _submit,
                              icon: _isSubmitting
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.login_rounded),
                              label: Text(_isSubmitting ? 'جاري تسجيل الدخول...' : 'تسجيل الدخول'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
