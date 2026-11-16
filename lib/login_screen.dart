import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'office_overview.dart' show AmRole, AmRoleX;

/// حسابات التجربة لزر التعبئة السريعة. تظهر في وضع التطوير فقط (kDebugMode).
/// اكتب هنا بريد وكلمة مرور كل حساب سجّلته. لا تضع كلمة مرور حقيقية تستخدمها في مكان آخر.
const _quickAccounts = <(String, String, String)>[
  ('مالك', 'osamamalotaibi@gmail.com', 'Test1234@'),
  ('مقاول', 'osama2003ot@gmail.com', 'Test1234@'),
  ('مكتب', 'osamaaa0911@gmail.com', 'Test1234@'),
];

/// دخول وإنشاء حساب. بعد النجاح يتولى AuthGate نقلك لقائمة المشاريع تلقائياً.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _signUp = false;
  bool _busy = false;
  bool _hide = true;
  AmRole _role = AmRole.owner;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    if (email.isEmpty || _pass.text.isEmpty) {
      setState(() => _error = 'اكتب البريد الإلكتروني وكلمة المرور.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_signUp) {
        await AuthService.signUp(name: _name.text, email: email, password: _pass.text, role: _role);
      } else {
        await AuthService.signIn(email, _pass.text);
      }
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'حدث خطأ غير متوقع.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Icon(Icons.apartment_rounded, size: 56, color: cs.primary),
                const SizedBox(height: 8),
                Text('عمارتي',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('متابعة بناء المنازل بين المقاول والمالك والمكتب الهندسي',
                    textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                const SizedBox(height: 24),
                if (_signUp) ...[
                  TextField(
                    controller: _name,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'الاسم', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'البريد الإلكتروني', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pass,
                  obscureText: _hide,
                  textDirection: TextDirection.ltr,
                  onSubmitted: (_) => _busy ? null : _submit(),
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                ),
                if (_signUp) ...[
                  const SizedBox(height: 16),
                  Text('نوع الحساب', style: TextStyle(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  SegmentedButton<AmRole>(
                    showSelectedIcon: false,
                    segments: [
                      for (final r in [AmRole.owner, AmRole.contractor, AmRole.office])
                        ButtonSegment(value: r, label: Text(r.label, style: const TextStyle(fontSize: 12.5))),
                    ],
                    selected: {_role},
                    onSelectionChanged: (s) => setState(() => _role = s.first),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: cs.error)),
                ],
                const SizedBox(height: 20),
                if (kDebugMode && !_signUp) ...[
                  Text('تعبئة سريعة ',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
                    for (final a in _quickAccounts)
                      ActionChip(
                        label: Text(a.$1),
                        onPressed: () => setState(() {
                          _email.text = a.$2;
                          _pass.text = a.$3;
                          _error = null;
                        }),
                      ),
                  ]),
                  const SizedBox(height: 14),
                ],
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  child: _busy
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_signUp ? 'إنشاء الحساب' : 'تسجيل الدخول'),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _signUp = !_signUp;
                            _error = null;
                          }),
                  child: Text(_signUp ? 'لدي حساب. تسجيل الدخول' : 'ليس لدي حساب. إنشاء حساب'),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}