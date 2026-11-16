import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'auth_service.dart';
import 'office_overview.dart' show AmRole, AmRoleX, amRoleFrom;

class ProjectSummary {
  final String id;
  final String name;
  final String location;
  final String status;
  final AmRole role;
  const ProjectSummary(this.id, this.name, this.location, this.status, this.role);

  String get statusLabel => switch (status) {
        'stopped' => 'متوقف',
        'completed' => 'مكتمل',
        _ => 'قيد التنفيذ',
      };
}

/// قائمة المشاريع وإنشاء مشروع جديد (من حساب المكتب الهندسي).
class ProjectsRepository {
  ProjectsRepository._();

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// المشاريع التي المستخدم عضو فيها (عبر الحقل memberIds).
  static Stream<List<ProjectSummary>> mine(String uid) =>
      _db.collection('projects').where('memberIds', arrayContains: uid).snapshots().map((q) {
        final list = <ProjectSummary>[];
        for (final d in q.docs) {
          final m = d.data();
          final roles = Map<String, dynamic>.from(m['roles'] as Map? ?? {});
          final r = amRoleFrom(roles[uid]);
          if (r == null) continue;
          list.add(ProjectSummary(d.id, '${m['name'] ?? ''}', '${m['location'] ?? ''}', '${m['status'] ?? 'inProgress'}', r));
        }
        list.sort((a, b) => a.name.compareTo(b.name));
        return list;
      });

  static const _defaultStages = <(String, String, int, String)>[
    ('الأعمال الترابية والأساسات', '٤ أسابيع', 15, 'الحفر والردم وصب الأساسات والقواعد.'),
    ('الهيكل الخرساني', '٨ أسابيع', 30, 'الأعمدة والكمرات والأسقف بعد فحص حديد التسليح.'),
    ('أعمال البناء', '٦ أسابيع', 15, 'بناء الجدران الخارجية والداخلية.'),
    ('التمديدات الكهربائية والصحية', '٥ أسابيع', 15, 'تمديدات الكهرباء والسباكة والتكييف.'),
    ('التشطيبات', '٨ أسابيع', 20, 'اللياسة والدهانات والأرضيات والأبواب.'),
    ('الفحص النهائي والتسليم', '٢ أسبوع', 5, 'الفحص الفني النهائي وتسليم المشروع.'),
  ];

  /// ينشئ المشروع بمراحله الافتراضية. يرجع رسالة خطأ أو null عند النجاح.
  /// المالك والمقاول يجب أن يكونا مسجّلين مسبقاً بالبريد الذي يكتبه المكتب.
  static Future<String?> create({
    required AppProfile office,
    required String name,
    required String location,
    required String ownerEmail,
    required String contractorEmail,
  }) async {
    if (name.trim().isEmpty) return 'اكتب اسم المشروع.';
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid != office.uid) return 'سجّل الدخول أولاً.';
    try {
      final owner = await _find(ownerEmail, AmRole.owner);
      if (owner.err != null) return 'المالك: ${owner.err}';
      final contractor = await _find(contractorEmail, AmRole.contractor);
      if (contractor.err != null) return 'المقاول: ${contractor.err}';

      final p = _db.collection('projects').doc();
      final b = _db.batch();
      b.set(p, {
        'name': name.trim(),
        'location': location.trim(),
        'status': 'inProgress',
        'curStage': 's1',
        'pct': 0,
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
        'roles': {uid: 'office', owner.uid!: 'owner', contractor.uid!: 'contractor'},
        'memberIds': [uid, owner.uid!, contractor.uid!],
      });
      for (var i = 0; i < _defaultStages.length; i++) {
        final s = _defaultStages[i];
        b.set(p.collection('stages').doc('s${i + 1}'), {
          'order': i + 1,
          'name': s.$1,
          'period': s.$2,
          'weight': s.$3,
          'desc': s.$4,
          'tech': 'pending',
          'owner': 'notSent',
          'requested': false,
        });
      }
      b.set(p.collection('log').doc(), {
        'by': AmRole.office.label,
        'what': 'أنشأ المشروع',
        'note': '',
        'time': '',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await b.commit();
      return null;
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied'
          ? 'غير مسموح. تأكد أن حسابك مكتب هندسي وأن قواعد Firestore منشورة.'
          : 'تعذّر إنشاء المشروع (${e.code}).';
    } catch (_) {
      return 'تعذّر إنشاء المشروع.';
    }
  }

  static Future<({String? uid, String? err})> _find(String email, AmRole role) async {
    final e = email.trim().toLowerCase();
    if (e.isEmpty) return (uid: null, err: 'اكتب البريد الإلكتروني.');
    final q = await _db.collection('users').where('email', isEqualTo: e).limit(1).get();
    if (q.docs.isEmpty) return (uid: null, err: 'لا يوجد حساب بهذا البريد. اطلب منه التسجيل أولاً.');
    final d = q.docs.first;
    if (d.data()['role'] != role.name) return (uid: null, err: 'هذا الحساب ليس بدور ${role.label}.');
    return (uid: d.id, err: null);
  }
}