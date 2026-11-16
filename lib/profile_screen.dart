import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'office_overview.dart' show AmRoleX;

class ProfileScreen extends StatefulWidget {
  final AppProfile profile;
  const ProfileScreen({super.key, required this.profile});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _name = TextEditingController(text: widget.profile.name);
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    String msg = 'تم حفظ الاسم';
    try {
      await AuthService.updateName(widget.profile.uid, _name.text);
    } on AuthFailure catch (e) {
      msg = e.message;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _logout() async {
    Navigator.of(context).popUntil((r) => r.isFirst);
    await AuthService.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    return Scaffold(
      appBar: AppBar(title: const Text('حسابي')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: const Text('نوع الحساب'),
            subtitle: Text(p.role.label),
          ),
          ListTile(
            leading: const Icon(Icons.email_outlined),
            title: const Text('البريد الإلكتروني'),
            subtitle: Text(p.email, textDirection: TextDirection.ltr),
          ),
          const SizedBox(height: 8),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'الاسم', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          FilledButton(onPressed: _busy ? null : _save, child: const Text('حفظ الاسم')),
          const SizedBox(height: 24),
          OutlinedButton.icon(onPressed: _logout, icon: const Icon(Icons.logout_rounded), label: const Text('تسجيل الخروج')),
        ],
      ),
    );
  }
}