import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'login_screen.dart';
import 'projects_screen.dart';

/// يوجّه حسب حالة الدخول: بدون حساب → الدخول، مع حساب → قائمة المشاريع.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.authChanges,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const _Loading();
        final user = snap.data;
        if (user == null) return const LoginScreen();
        return StreamBuilder<AppProfile?>(
          key: ValueKey(user.uid),
          stream: AuthService.profile(user.uid),
          builder: (context, ps) {
            if (ps.hasError) {
              return _Problem(text: 'تعذّر قراءة بيانات الحساب. راجع قواعد Firestore واتصال الإنترنت.');
            }
            if (ps.connectionState == ConnectionState.waiting) return const _Loading();
            final profile = ps.data;
            if (profile == null) {
              return _Problem(text: 'جارٍ تجهيز الحساب. إن استمر هذا فالحساب بلا دور، سجّل الخروج وأنشئ حساباً جديداً.');
            }
            return ProjectsScreen(profile: profile);
          },
        );
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _Problem extends StatelessWidget {
  final String text;
  const _Problem({required this.text});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(text, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: AuthService.signOut, child: const Text('تسجيل الخروج')),
            ]),
          ),
        ),
      );
}