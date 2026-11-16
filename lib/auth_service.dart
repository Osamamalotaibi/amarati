import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'office_overview.dart' show AmRole, amRoleFrom;

/// بيانات الحساب المحفوظة في `users/{uid}`.
class AppProfile {
  final String uid;
  final String name;
  final String email;
  final AmRole role;
  const AppProfile(this.uid, this.name, this.email, this.role);
}

/// الدخول وإنشاء الحسابات وملف المستخدم عبر Firebase Authentication وFirestore.
class AuthService {
  AuthService._();

  static FirebaseAuth get _auth => FirebaseAuth.instance;
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static Stream<User?> get authChanges => _auth.authStateChanges();
  static User? get currentUser => _auth.currentUser;

  /// ملف المستخدم لحظياً. null إذا لم تُنشأ وثيقة المستخدم بعد.
  static Stream<AppProfile?> profile(String uid) => _db.collection('users').doc(uid).snapshots().map((d) {
        final m = d.data();
        if (m == null) return null;
        final role = amRoleFrom(m['role']);
        if (role == null) return null;
        return AppProfile(uid, '${m['name'] ?? ''}', '${m['email'] ?? ''}', role);
      });

  static Future<void> signIn(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_message(e.code));
    }
  }

  /// ينشئ الحساب ثم وثيقة المستخدم (الدور والاسم). عند فشل الكتابة يُحذف الحساب كي لا يبقى بلا دور.
  static Future<void> signUp({
    required String name,
    required String email,
    required String password,
    required AmRole role,
  }) async {
    if (name.trim().isEmpty) throw const AuthFailure('اكتب الاسم.');
    UserCredential cred;
    try {
      cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_message(e.code));
    }
    try {
      await _db.collection('users').doc(cred.user!.uid).set({
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'role': role.name,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      try {
        await cred.user!.delete();
      } catch (_) {
        await _auth.signOut();
      }
      throw AuthFailure(e.code == 'permission-denied'
          ? 'قواعد Firestore تمنع إنشاء ملف الحساب.'
          : 'تعذّر حفظ بيانات الحساب (${e.code}).');
    }
  }

  static Future<void> updateName(String uid, String name) async {
    if (name.trim().isEmpty) throw const AuthFailure('الاسم فارغ.');
    try {
      await _db.collection('users').doc(uid).update({'name': name.trim()});
    } on FirebaseException catch (e) {
      throw AuthFailure('تعذّر حفظ الاسم (${e.code}).');
    }
  }

  static Future<void> signOut() => _auth.signOut();

  static String _message(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
      case 'invalid-email':
        return 'صيغة البريد الإلكتروني غير صحيحة.';
      case 'email-already-in-use':
        return 'هذا البريد مسجّل مسبقاً. سجّل الدخول بدلاً من ذلك.';
      case 'user-disabled':
        return 'هذا الحساب موقوف.';
      case 'too-many-requests':
        return 'محاولات كثيرة. انتظر قليلاً ثم جرّب مرة أخرى.';
      case 'network-request-failed':
        return 'لا يوجد اتصال بالإنترنت.';
      case 'operation-not-allowed':
        return 'تسجيل الدخول بالبريد غير مفعّل في Firebase Authentication.';
      case 'weak-password':
        return 'كلمة المرور ضعيفة (٦ خانات على الأقل).';
      default:
        return 'تعذّر إتمام العملية ($code).';
    }
  }
}

class AuthFailure implements Exception {
  final String message;
  const AuthFailure(this.message);
  @override
  String toString() => message;
}