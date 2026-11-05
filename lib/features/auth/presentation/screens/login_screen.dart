import 'package:flutter/material.dart';
import 'package:amarati/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:amarati/features/owner/presentation/screens/owner_dashboard.dart';
import 'package:amarati/features/contractor/presentation/screens/contractor_dashboard.dart';

/// شاشة تسجيل الدخول بتصميم عمارتي (مطابقة لنسخة الويب).
/// الخطان: NotoKufiArabic للعناوين وIBMPlexSansArabic للنص (بدونهما يعمل بخط النظام).
const _body = 'IBMPlexSansArabic';
const _disp = 'NotoKufiArabic';
const _demoPassword = '123456';

class _Account {
  final String role; // office | owner | contractor
  final String label;
  final String email;
  const _Account(this.role, this.label, this.email);
}

const _accounts = <_Account>[
  _Account('contractor', 'المقاول', 'contractor@amarati.sa'),
  _Account('owner', 'المالك', 'owner@amarati.sa'),
  _Account('office', 'المكتب الهندسي', 'office@amarati.sa'),
];

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  void goToRole(BuildContext context, String role) {
  if (role == "office") {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const DashboardScreen(),
      ),
    );
  } else if (role == "owner") {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
builder: (_) => const OwnerDashboard(),
      ),
    );
  } else if (role == "contractor") {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const ContractorDashboard(),
      ),
    );
  }
}

  void _submit() {
    final e = _email.text.trim().toLowerCase();
    final p = _pass.text;
    if (e.isEmpty || p.isEmpty) {
      setState(() => _error = 'أدخل البريد الإلكتروني وكلمة المرور.');
      return;
    }
    final match = _accounts.where((a) => a.email == e);
    if (match.isEmpty || p != _demoPassword) {
      setState(() => _error = 'البريد الإلكتروني أو كلمة المرور غير صحيحة. جرّب أحد الحسابات التجريبية.');
      return;
    }
    setState(() => _error = null);
    goToRole(context, match.first.role);
  }

  void _forgot() {
    final s = ScaffoldMessenger.of(context);
    s.hideCurrentSnackBar();
    s.showSnackBar(SnackBar(
      content: const Text('استرجاع كلمة المرور غير متاح في النسخة التجريبية', style: TextStyle(fontFamily: _body)),
      backgroundColor: const Color(0xFF133C2D),
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = _Pal(Theme.of(context).brightness == Brightness.dark);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: DefaultTextStyle.merge(
          style: TextStyle(fontFamily: _body, color: p.ink, height: 1.55),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: SizedBox(
                        width: 76,
                        height: 76,
                        child: CustomPaint(painter: _LogoPainter(dark: p.dark)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'عمارتي',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: _disp,
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                        color: p.brand,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14.5, color: p.muted),
                    ),
                    const SizedBox(height: 16),

                    // ---------------- بطاقة تسجيل الدخول
                    _Card(p: p, children: [
                      _FieldLabel(p: p, text: 'البريد الإلكتروني'),
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        textDirection: TextDirection.ltr,
                        autofillHints: const [AutofillHints.username],
                        decoration: _inputDeco(p, 'name@example.com'),
                      ),
                      _FieldLabel(p: p, text: 'كلمة المرور'),
                      TextField(
                        controller: _pass,
                        obscureText: true,
                        textDirection: TextDirection.ltr,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => _submit(),
                        decoration: _inputDeco(p, ''),
                      ),
                      if (_error != null)
                        Text(_error!, style: TextStyle(fontSize: 13, color: p.bad)),
                      SizedBox(
                        height: 48,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: p.brand,
                            foregroundColor: p.onBrand,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            textStyle: const TextStyle(fontFamily: _body, fontWeight: FontWeight.w600, fontSize: 15),
                          ),
                          onPressed: _submit,
                          child: const Text('تسجيل الدخول'),
                        ),
                      ),
                      Center(
                        child: TextButton(
                          onPressed: _forgot,
                          style: TextButton.styleFrom(foregroundColor: p.brand),
                          child: const Text(
                            'نسيت كلمة المرور؟',
                            style: TextStyle(decoration: TextDecoration.underline, fontFamily: _body),
                          ),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 14),

                    // ---------------- الحسابات التجريبية
                    _Card(p: p, children: [
                      Text('حسابات تجريبية',
                          style: TextStyle(fontFamily: _disp, fontSize: 15, fontWeight: FontWeight.w600, height: 1.5, color: p.ink)),
                      Text('كلمة المرور لجميع الحسابات: $_demoPassword', style: TextStyle(fontSize: 13, color: p.muted)),
                      for (final a in _accounts) _DemoButton(p: p, account: a, onTap: () => goToRole(context, a.role)),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- مكونات

class _DemoButton extends StatelessWidget {
  final _Pal p;
  final _Account account;
  final VoidCallback onTap;
  const _DemoButton({required this.p, required this.account, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: p.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Text(account.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                account.email,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.left,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: p.muted),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final _Pal p;
  final List<Widget> children;
  const _Card({required this.p, required this.children});

  @override
  Widget build(BuildContext context) {
    final spaced = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) spaced.add(const SizedBox(height: 10));
      spaced.add(children[i]);
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: spaced),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final _Pal p;
  final String text;
  const _FieldLabel({required this.p, required this.text});
  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(fontSize: 13, color: p.muted));
}

InputDecoration _inputDeco(_Pal p, String hint) {
  final b = OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: p.line),
  );
  return InputDecoration(
    hintText: hint.isEmpty ? null : hint,
    hintStyle: TextStyle(color: p.muted),
    filled: true,
    fillColor: p.field,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    border: b,
    enabledBorder: b,
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: p.brand, width: 1.6),
    ),
  );
}

// ---------------------------------------------------------------- الشعار

class _LogoPainter extends CustomPainter {
  final bool dark;
  const _LogoPainter({required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 80, size.height / 80);
    final tall = Paint()..color = const Color(0xFF1D5B44);
    final low = Paint()..color = dark ? const Color(0xFF0C2A1F) : const Color(0xFF133C2D);
    final gold = Paint()..color = const Color(0xFFD2AA55);
    final lightW = Paint()..color = const Color(0xFFD9E6DD);

    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(14, 10, 26, 60), const Radius.circular(3)), tall);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(42, 26, 24, 44), const Radius.circular(3)), low);

    // نوافذ البرج الطويل
    canvas.drawRect(const Rect.fromLTWH(20, 18, 6, 6), gold);
    for (final r in const [
      Rect.fromLTWH(29, 18, 6, 6),
      Rect.fromLTWH(20, 30, 6, 6),
      Rect.fromLTWH(29, 30, 6, 6),
      Rect.fromLTWH(20, 42, 6, 6),
      Rect.fromLTWH(29, 42, 6, 6),
    ]) {
      canvas.drawRect(r, lightW);
    }
    // نوافذ المبنى الأقصر
    canvas.drawRect(const Rect.fromLTWH(48, 34, 5, 5), gold);
    for (final r in const [
      Rect.fromLTWH(57, 34, 5, 5),
      Rect.fromLTWH(48, 46, 5, 5),
      Rect.fromLTWH(57, 46, 5, 5),
    ]) {
      canvas.drawRect(r, lightW);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LogoPainter old) => old.dark != dark;
}

// ---------------------------------------------------------------- الألوان

class _Pal {
  final bool dark;
  const _Pal(this.dark);
  Color get bg => dark ? const Color(0xFF0F1612) : const Color(0xFFEDEFE6);
  Color get surface => dark ? const Color(0xFF17211B) : Colors.white;
  Color get field => dark ? const Color(0xFF111A15) : const Color(0xFFF6F7F1);
  Color get line => dark ? const Color(0xFF2A372F) : const Color(0xFFD9DED2);
  Color get ink => dark ? const Color(0xFFE8EEE6) : const Color(0xFF16231C);
  Color get muted => dark ? const Color(0xFF97A59B) : const Color(0xFF64716A);
  Color get brand => dark ? const Color(0xFF44A07A) : const Color(0xFF1D5B44);
  Color get onBrand => dark ? const Color(0xFF06140E) : Colors.white;
  Color get bad => dark ? const Color(0xFFF0A89B) : const Color(0xFF9A3224);
}