import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// واجهة المشروع المشتركة بين المكتب الهندسي والمالك والمقاول.
/// - البيانات من Firebase: وثيقة المشروع `projects/{id}` ومجموعاتها الفرعية
///   (stages, updates, issues, log, notifs) وتُحدَّث لحظياً على كل الأجهزة.
/// - دور المستخدم في المشروع يُقرأ من `projects/{id}.roles`، والصلاحيات تُفرض في قواعد Firestore أيضاً.
/// الخطان: NotoKufiArabic للعناوين وIBMPlexSansArabic للنص (بدونهما يعمل بخط النظام).
const _body = 'IBMPlexSansArabic';
const _disp = 'NotoKufiArabic';

enum AmRole { office, owner, contractor }

extension AmRoleX on AmRole {
  String get label => switch (this) {
        AmRole.office => 'المكتب الهندسي',
        AmRole.owner => 'المالك',
        AmRole.contractor => 'المقاول',
      };
  String get opsTab => switch (this) {
        AmRole.office => 'العمليات',
        AmRole.owner => 'اعتماد المرحلة',
        AmRole.contractor => 'تنفيذ المرحلة',
      };
}

AmRole? amRoleFrom(Object? name) {
  for (final r in AmRole.values) {
    if (r.name == name) return r;
  }
  return null;
}

String _ar(Object v) => v
    .toString()
    .replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

/// التاريخ والوقت الحاليان بصيغة عربية للعرض في السجلات.
String _now() {
  final d = DateTime.now();
  const m = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  return _ar('${d.day} ${m[d.month - 1]} ${d.year}، $h:$mm ${d.hour < 12 ? 'ص' : 'م'}');
}

// ================================================================ النماذج

enum _Tech { pending, approved, rejected }

enum _Owner { notSent, pending, approved, rejected }

enum _UStatus { review, accepted, returned }

enum _IStatus { open, review, closed }

enum _PStatus { inProgress, stopped, completed }

T _en<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

int _int(Object? v, [int d = 0]) => v is num ? v.toInt() : d;
String _str(Object? v) => v == null ? '' : '$v';

List<Map<String, dynamic>> _ml(Object? v) =>
    [for (final e in (v as List? ?? const [])) Map<String, dynamic>.from(e as Map)];

DateTime _ts(Object? v) => v is Timestamp ? v.toDate() : DateTime.now();

class _Stage {
  final String id;
  final int order;
  String name;
  String period;
  int weight;
  String desc;
  _Tech tech;
  _Owner owner;
  bool requested;
  _Stage(this.id, this.order, this.name, this.period, this.weight, this.desc, this.tech, this.owner, this.requested);
  factory _Stage.fromMap(String id, Map<String, dynamic> m) => _Stage(
        id,
        _int(m['order']),
        _str(m['name']),
        _str(m['period']),
        _int(m['weight'], 1),
        _str(m['desc']),
        _en(_Tech.values, m['tech'], _Tech.pending),
        _en(_Owner.values, m['owner'], _Owner.notSent),
        m['requested'] == true,
      );
}

class _Entry {
  final String by;
  final String what;
  final String note;
  final String time;
  const _Entry(this.by, this.what, this.note, this.time);
  Map<String, dynamic> toMap() => {'by': by, 'what': what, 'note': note, 'time': time};
  factory _Entry.fromMap(Map<String, dynamic> m) =>
      _Entry(_str(m['by']), _str(m['what']), _str(m['note']), _str(m['time']));
}

class _Upd {
  final String id;
  final String title;
  final int pct;
  final String notes;
  final String time;
  final int photos;
  final _UStatus status;
  final String decision;
  final String decisionBy;
  const _Upd(this.id, this.title, this.pct, this.notes, this.time, this.photos, this.status, this.decision, this.decisionBy);
  factory _Upd.fromMap(String id, Map<String, dynamic> m) => _Upd(
        id,
        _str(m['title']),
        _int(m['pct']),
        _str(m['notes']),
        _str(m['time']),
        _int(m['photos']),
        _en(_UStatus.values, m['status'], _UStatus.review),
        _str(m['decision']),
        _str(m['decisionBy']),
      );
}

class _Iss {
  final String id;
  int no;
  final String text;
  final String from;
  final String time;
  final _IStatus status;
  final List<_Entry> log;
  _Iss(this.id, this.no, this.text, this.from, this.time, this.status, this.log);
  factory _Iss.fromMap(String id, Map<String, dynamic> m) => _Iss(
        id,
        0,
        _str(m['text']),
        _str(m['from']),
        _str(m['time']),
        _en(_IStatus.values, m['status'], _IStatus.open),
        [for (final e in _ml(m['log'])) _Entry.fromMap(e)],
      );
}

class _DocI {
  final String name;
  final String cat;
  final String size;
  final String by;
  final String time;
  const _DocI(this.name, this.cat, this.size, this.by, this.time);
}

class _Notif {
  final String id;
  final String text;
  final String time;
  final DateTime at;
  final List<String> seenBy;
  const _Notif(this.id, this.text, this.time, this.at, this.seenBy);
  factory _Notif.fromMap(String id, Map<String, dynamic> m) => _Notif(
        id,
        _str(m['text']),
        _str(m['time']),
        _ts(m['createdAt']),
        [for (final u in (m['seenBy'] as List? ?? const [])) '$u'],
      );
}

class _Task {
  final String text;
  final int tab;
  const _Task(this.text, this.tab);
}

// ================================================================ مخزن المشروع (Firestore)

/// يستمع لوثيقة المشروع ومجموعاته الفرعية ويكتب القرارات والتحديثات.
/// كل كاتب يتحقق من الصلاحية هنا (لرسالة واضحة للمستخدم)، وقواعد Firestore تفرضها على الخادم.
class _ProjectStore extends ChangeNotifier {
  _ProjectStore(this.pid) : _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  final String pid;
  final String _uid;

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> get _p => _db.collection('projects').doc(pid);

  bool loading = true;
  String? fatal;
  String? syncError;
  bool _gotProject = false;
  bool _gotStages = false;
  bool _notifsStarted = false;
  final List<StreamSubscription<dynamic>> _subs = [];

  String name = '';
  String location = '';
  _PStatus status = _PStatus.inProgress;
  String curId = '';
  int pct = 0;
  AmRole? _myRole;
  List<_Stage> stages = [];
  List<_Upd> updates = [];
  List<_Iss> issues = [];
  List<_Entry> log = [];
  List<_Notif> notifs = [];

  /// المستندات محلية حالياً، وتُربط بـ Storage لاحقاً.
  final List<_DocI> docs = const [
    _DocI('مخطط التسليح – سقف الدور الأرضي.pdf', 'مخطط', '2.4 MB', 'المكتب الهندسي', '١٥ أكتوبر ٢٠٢٦'),
    _DocI('قائمة الفحص قبل الصب.pdf', 'فحص', '310 KB', 'المكتب الهندسي', '١٥ أكتوبر ٢٠٢٦'),
    _DocI('فاتورة حديد التسليح.pdf', 'فاتورة', '640 KB', 'المقاول', '١٢ أكتوبر ٢٠٢٦'),
    _DocI('رخصة البناء.pdf', 'ترخيص', '1.1 MB', 'المالك', '٢ سبتمبر ٢٠٢٦'),
  ];

  AmRole get myRole => _myRole ?? AmRole.owner;

  // ---------- الاستماع ----------
  void start() {
    if (_subs.isNotEmpty) return;
    _subs.add(_p.snapshots().listen((s) {
      if (!s.exists) {
        _die('المشروع غير موجود أو لا تملك صلاحية الوصول إليه.');
        return;
      }
      final m = s.data()!;
      name = _str(m['name']);
      location = _str(m['location']);
      status = _en(_PStatus.values, m['status'], _PStatus.inProgress);
      curId = _str(m['curStage']);
      pct = _int(m['pct']);
      final roles = Map<String, dynamic>.from(m['roles'] as Map? ?? {});
      _myRole = amRoleFrom(roles[_uid]);
      if (_myRole == null) {
        _die('لست عضواً في هذا المشروع.');
        return;
      }
      _gotProject = true;
      if (!_notifsStarted) {
        _notifsStarted = true;
        _subs.add(_p.collection('notifs').where('toRoles', arrayContains: _myRole!.name).snapshots().listen((q) {
          notifs = [for (final d in q.docs) _Notif.fromMap(d.id, d.data())]..sort((a, b) => b.at.compareTo(a.at));
          notifyListeners();
        }, onError: _fail));
      }
      _ready();
    }, onError: _fail));
    _subs.add(_p.collection('stages').orderBy('order').snapshots().listen((q) {
      stages = [for (final d in q.docs) _Stage.fromMap(d.id, d.data())];
      _gotStages = true;
      _ready();
    }, onError: _fail));
    _subs.add(_p.collection('updates').orderBy('createdAt', descending: true).snapshots().listen((q) {
      updates = [for (final d in q.docs) _Upd.fromMap(d.id, d.data())];
      notifyListeners();
    }, onError: _fail));
    _subs.add(_p.collection('issues').orderBy('createdAt').snapshots().listen((q) {
      final list = [for (final d in q.docs) _Iss.fromMap(d.id, d.data())];
      for (var i = 0; i < list.length; i++) {
        list[i].no = i + 1;
      }
      issues = list.reversed.toList();
      notifyListeners();
    }, onError: _fail));
    _subs.add(_p.collection('log').orderBy('createdAt').snapshots().listen((q) {
      log = [for (final d in q.docs) _Entry.fromMap(d.data())];
      notifyListeners();
    }, onError: _fail));
  }

  void _ready() {
    if (_gotProject && _gotStages && loading) {
      loading = false;
    }
    if (_gotProject && _gotStages) {
      syncError = null;
      notifyListeners();
    }
  }

  void _die(String msg) {
    fatal = msg;
    loading = false;
    notifyListeners();
  }

  void _fail(Object e) {
    final denied = e is FirebaseException && e.code == 'permission-denied';
    if (loading) {
      _die(denied ? 'قواعد Firestore تمنع الوصول لهذا المشروع.' : 'تعذّر تحميل المشروع (${e is FirebaseException ? e.code : e}).');
    } else {
      syncError = denied ? 'قواعد Firestore تمنع جزءاً من البيانات.' : 'انقطع الاتصال بـ Firebase.';
      notifyListeners();
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  // ---------- مشتقات ----------
  int get cur {
    final i = stages.indexWhere((s) => s.id == curId);
    return i < 0 ? 0 : i;
  }

  _Stage? get curStage => stages.isEmpty ? null : stages[cur];
  _Stage? get next => cur + 1 < stages.length ? stages[cur + 1] : null;
  _Tech get tech => next?.tech ?? _Tech.pending;
  _Owner get owner => next?.owner ?? _Owner.notSent;
  bool get requested => next?.requested ?? false;
  String? get desc => next?.desc;
  bool get both => tech == _Tech.approved && owner == _Owner.approved;
  int get approvedCount => (tech == _Tech.approved ? 1 : 0) + (owner == _Owner.approved ? 1 : 0);
  bool get active => status == _PStatus.inProgress;

  int get overall {
    if (stages.isEmpty) return 0;
    var total = 0;
    var done = 0.0;
    for (var i = 0; i < stages.length; i++) {
      total += stages[i].weight;
      if (i < cur) done += stages[i].weight;
    }
    if (total == 0) return 0;
    done += stages[cur].weight * pct / 100;
    return (done / total * 100).round();
  }

  int issueBadge() => issues
      .where((i) => i.status == _IStatus.open || (i.status == _IStatus.review && myRole == AmRole.office))
      .length;

  int unseen() => notifs.where((n) => !n.seenBy.contains(_uid)).length;

  Future<void> markSeen() async {
    final fresh = notifs.where((n) => !n.seenBy.contains(_uid)).toList();
    if (fresh.isEmpty) return;
    try {
      final b = _db.batch();
      for (final n in fresh) {
        b.update(_p.collection('notifs').doc(n.id), {
          'seenBy': FieldValue.arrayUnion([_uid]),
        });
      }
      await b.commit();
    } catch (_) {
      // فشل تعليم الإشعارات كمقروءة لا يؤثر على العمل.
    }
  }

  List<_Task> tasks() {
    final r = myRole;
    final t = <_Task>[];
    final n = next;
    final reviewing = updates.where((x) => x.status == _UStatus.review).length;
    if (status == _PStatus.stopped) {
      t.add(const _Task('المشروع متوقف حالياً. لا تُنفَّذ إجراءات حتى يُستأنف.', 0));
      return t;
    }
    if (r == AmRole.owner) {
      if (n != null && owner == _Owner.pending) t.add(_Task('طلب اعتماد مرحلة ${n.name} بانتظار قرارك', 1));
      if (reviewing > 0) t.add(_Task('${_ar(reviewing)} تحديث بانتظار مراجعتك', 2));
    } else if (r == AmRole.contractor) {
      final open = issues.where((x) => x.status == _IStatus.open).length;
      final returned = updates.where((x) => x.status == _UStatus.returned).length;
      if (n != null && both) t.add(_Task('اكتمل الاعتمادان. ابدأ مرحلة ${n.name}', 1));
      if (n != null && !requested) t.add(_Task('اطلب اعتماد مرحلة ${n.name}', 1));
      if (open > 0) t.add(_Task('${_ar(open)} ملاحظة بانتظار معالجتك', 3));
      if (returned > 0) t.add(_Task('${_ar(returned)} تحديث أُعيد للتعديل', 2));
      if (pct < 100) t.add(const _Task('أرسل تحديث اليوم بنسبة الإنجاز', 2));
    } else {
      if (n != null && requested && tech == _Tech.pending) t.add(_Task('راجع الاعتماد الفني لمرحلة ${n.name}', 1));
      if (n != null && (tech == _Tech.rejected || owner == _Owner.rejected)) {
        t.add(const _Task('المرحلة مرفوضة. عدّل التعريف ليُعاد الاعتماد', 1));
      }
      if (reviewing > 0) t.add(_Task('${_ar(reviewing)} تحديث بانتظار مراجعتك', 2));
      final rv = issues.where((x) => x.status == _IStatus.review).length;
      if (rv > 0) t.add(_Task('${_ar(rv)} معالجة بانتظار إغلاقك', 3));
    }
    return t;
  }

  // ---------- مساعدات الكتابة ----------
  Future<String?> _run(Future<String?> Function() body) async {
    try {
      return await body();
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied'
          ? 'غير مسموح بهذا الإجراء حسب قواعد الأمان.'
          : 'تعذّر الحفظ في Firebase (${e.code}).';
    } catch (_) {
      return 'تعذّر الحفظ في Firebase.';
    }
  }

  String? _need(AmRole by, Set<AmRole> allowed, String msg, {bool needActive = true}) {
    if (by != myRole || !allowed.contains(by)) return msg;
    if (needActive && !active) return 'المشروع ${status == _PStatus.stopped ? 'متوقف' : 'مكتمل'}.';
    return null;
  }

  void _addLog(dynamic w, AmRole by, String what, String note) {
    w.set(_p.collection('log').doc(), {
      'by': by.label,
      'what': what,
      'note': note.trim(),
      'time': _now(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  void _addNotif(dynamic w, String text, Iterable<AmRole> to) {
    w.set(_p.collection('notifs').doc(), {
      'text': text,
      'time': _now(),
      'toRoles': to.map((r) => r.name).toList(),
      'seenBy': <String>[],
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Iterable<AmRole> _others(AmRole by) => AmRole.values.where((r) => r != by);

  DocumentReference<Map<String, dynamic>> _stageRef(String id) => _p.collection('stages').doc(id);

  // ---------- المكتب: تعريف المراحل وحالة المشروع ----------
  Future<String?> editStage(AmRole by, String id, String name, String period, int weight, String desc) => _run(() async {
        final e = _need(by, {AmRole.office}, 'تعريف المراحل من صلاحية المكتب الهندسي.');
        if (e != null) return e;
        final i = stages.indexWhere((s) => s.id == id);
        if (i < 0) return 'المرحلة غير موجودة.';
        if (i <= cur) return 'لا يمكن تعديل مرحلة بدأت أو انتهت.';
        if (name.trim().isEmpty) return 'اكتب اسم المرحلة';
        if (weight < 1 || weight > 100) return 'وزن المرحلة بين ١ و١٠٠';
        final isNext = i == cur + 1;
        final b = _db.batch();
        b.update(_stageRef(id), {
          'name': name.trim(),
          'period': period.trim(),
          'weight': weight,
          'desc': desc.trim(),
          if (isNext) 'tech': 'pending',
          if (isNext) 'owner': 'notSent',
        });
        _addLog(b, by, isNext ? 'عدّل تعريف مرحلة ${name.trim()} وأعاد المراجعة' : 'عدّل تعريف مرحلة ${name.trim()}', '');
        if (isNext) _addNotif(b, 'عدّل المكتب الهندسي تعريف مرحلة ${name.trim()}', [AmRole.owner, AmRole.contractor]);
        await b.commit();
        return null;
      });

  Future<String?> addStage(AmRole by, String name, String period, int weight, String desc) => _run(() async {
        final e = _need(by, {AmRole.office}, 'تعريف المراحل من صلاحية المكتب الهندسي.');
        if (e != null) return e;
        if (name.trim().isEmpty) return 'اكتب اسم المرحلة';
        if (weight < 1 || weight > 100) return 'وزن المرحلة بين ١ و١٠٠';
        final order = stages.isEmpty ? 1 : stages.last.order + 1;
        final b = _db.batch();
        b.set(_p.collection('stages').doc(), {
          'order': order,
          'name': name.trim(),
          'period': period.trim().isEmpty ? 'تُحدَّد لاحقاً' : period.trim(),
          'weight': weight,
          'desc': desc.trim(),
          'tech': 'pending',
          'owner': 'notSent',
          'requested': false,
        });
        _addLog(b, by, 'أضاف مرحلة ${name.trim()}', '');
        await b.commit();
        return null;
      });

  Future<String?> deleteStage(AmRole by, String id) => _run(() async {
        final e = _need(by, {AmRole.office}, 'تعريف المراحل من صلاحية المكتب الهندسي.');
        if (e != null) return e;
        final i = stages.indexWhere((s) => s.id == id);
        if (i < 0) return 'المرحلة غير موجودة.';
        if (i <= cur + 1) return 'لا يمكن حذف المرحلة الحالية أو القادمة.';
        final b = _db.batch();
        b.delete(_stageRef(id));
        _addLog(b, by, 'حذف مرحلة ${stages[i].name}', '');
        await b.commit();
        return null;
      });

  Future<String?> setStatus(AmRole by, _PStatus s) => _run(() async {
        final e = _need(by, {AmRole.office}, 'تغيير حالة المشروع من صلاحية المكتب الهندسي.', needActive: false);
        if (e != null) return e;
        if (s == status) return null;
        final label = switch (s) {
          _PStatus.inProgress => 'قيد التنفيذ',
          _PStatus.stopped => 'متوقف',
          _PStatus.completed => 'مكتمل',
        };
        final b = _db.batch();
        b.update(_p, {'status': s.name});
        _addLog(b, by, 'غيّر حالة المشروع إلى $label', '');
        _addNotif(b, 'أصبحت حالة المشروع: $label', _others(by));
        await b.commit();
        return null;
      });

  // ---------- دورة الاعتماد ----------
  Future<String?> requestApproval(AmRole by) => _run(() async {
        final e = _need(by, {AmRole.contractor}, 'طلب الاعتماد من صلاحية المقاول.');
        if (e != null) return e;
        final n = next;
        if (n == null) return 'لا توجد مرحلة قادمة.';
        if (n.requested) return 'أُرسل الطلب مسبقاً.';
        final b = _db.batch();
        b.update(_stageRef(n.id), {'requested': true, 'tech': 'pending', 'owner': 'notSent'});
        _addLog(b, by, 'طلب اعتماد مرحلة ${n.name}', '');
        _addNotif(b, 'طلب المقاول اعتماد مرحلة ${n.name}', [AmRole.office]);
        await b.commit();
        return null;
      });

  Future<String?> techDecide(AmRole by, bool approve, String note) => _run(() async {
        final e = _need(by, {AmRole.office}, 'الاعتماد الفني من صلاحية المكتب الهندسي فقط.');
        if (e != null) return e;
        final n = next;
        if (n == null) return 'لا توجد مرحلة قادمة.';
        if (!approve && note.trim().isEmpty) return 'اكتب سبب الرفض';
        return _db.runTransaction<String?>((t) async {
          final m = (await t.get(_stageRef(n.id))).data();
          if (m == null) return 'المرحلة غير موجودة.';
          if (m['requested'] != true) return 'بانتظار طلب المقاول لاعتماد المرحلة.';
          if (m['tech'] != 'pending') return 'تم اتخاذ القرار الفني مسبقاً.';
          t.update(_stageRef(n.id), {
            'tech': approve ? 'approved' : 'rejected',
            if (approve) 'owner': 'pending',
          });
          _addLog(t, by, approve ? 'اعتمد المرحلة فنياً' : 'رفض المرحلة فنياً', note);
          _addNotif(
              t,
              approve
                  ? 'اعتمد المكتب الهندسي فنياً مرحلة ${n.name}. بانتظار موافقتك'
                  : 'رفض المكتب الهندسي مرحلة ${n.name} فنياً',
              approve ? [AmRole.owner] : [AmRole.owner, AmRole.contractor]);
          return null;
        });
      });

  Future<String?> ownerDecide(AmRole by, bool approve, String note) => _run(() async {
        final e = _need(by, {AmRole.owner}, 'قرار المالك لا يُسجَّل إلا من حساب المالك.');
        if (e != null) return e;
        final n = next;
        if (n == null) return 'لا توجد مرحلة قادمة.';
        if (!approve && note.trim().isEmpty) return 'اكتب سبب الرفض';
        return _db.runTransaction<String?>((t) async {
          final m = (await t.get(_stageRef(n.id))).data();
          if (m == null) return 'المرحلة غير موجودة.';
          if (m['owner'] != 'pending') return 'لا يوجد طلب بانتظار قرارك.';
          t.update(_stageRef(n.id), {'owner': approve ? 'approved' : 'rejected'});
          _addLog(t, by, approve ? 'وافق على المرحلة' : 'رفض المرحلة', note);
          _addNotif(t, approve ? 'وافق المالك على مرحلة ${n.name}' : 'رفض المالك مرحلة ${n.name}',
              approve ? [AmRole.office, AmRole.contractor] : [AmRole.office, AmRole.contractor]);
          if (approve) _addNotif(t, 'اكتمل الاعتمادان. يمكنك بدء مرحلة ${n.name}', [AmRole.contractor]);
          return null;
        });
      });

  Future<String?> startNext(AmRole by) => _run(() async {
        final e = _need(by, {AmRole.contractor}, 'بدء المرحلة من صلاحية المقاول.');
        if (e != null) return e;
        final n = next;
        if (n == null) return 'لا توجد مرحلة قادمة.';
        if (!both) return 'لا تبدأ المرحلة قبل اعتماد المكتب الهندسي والمالك معاً.';
        if (pct < 100) return 'أنهِ أعمال المرحلة الحالية (١٠٠٪) أولاً بتحديث يومي.';
        final b = _db.batch();
        b.update(_p, {'curStage': n.id, 'pct': 0});
        _addLog(b, by, 'بدأ مرحلة ${n.name}', '');
        _addNotif(b, 'بدأ المقاول مرحلة ${n.name}', [AmRole.office, AmRole.owner]);
        await b.commit();
        return null;
      });

  // ---------- التحديثات ----------
  Future<String?> submitUpdate(AmRole by, String title, int newPct, String notes, int photos) => _run(() async {
        final e = _need(by, {AmRole.contractor}, 'إرسال التحديث من صلاحية المقاول.');
        if (e != null) return e;
        if (notes.trim().isEmpty) return 'اكتب ملاحظات التحديث';
        if (newPct < pct) return 'نسبة الإنجاز لا تقل عن النسبة الحالية (${_ar(pct)}%).';
        final b = _db.batch();
        b.set(_p.collection('updates').doc(), {
          'title': title,
          'pct': newPct,
          'notes': notes.trim(),
          'photos': photos,
          'status': 'review',
          'decision': '',
          'decisionBy': '',
          'time': '${_now()} • المقاول',
          'createdAt': FieldValue.serverTimestamp(),
        });
        if (newPct != pct) b.update(_p, {'pct': newPct});
        _addNotif(b, 'أرسل المقاول تحديثاً جديداً: $title', [AmRole.office, AmRole.owner]);
        await b.commit();
        return null;
      });

  Future<String?> reviewUpdate(AmRole by, String id, bool accept, String note) => _run(() async {
        final e = _need(by, {AmRole.office, AmRole.owner}, 'مراجعة التحديثات من صلاحية المكتب والمالك.');
        if (e != null) return e;
        if (!accept && note.trim().isEmpty) return 'اكتب ما يحتاج إلى تعديل';
        final ref = _p.collection('updates').doc(id);
        return _db.runTransaction<String?>((t) async {
          final m = (await t.get(ref)).data();
          if (m == null) return 'التحديث غير موجود.';
          if (m['status'] != 'review') return 'تمت مراجعة هذا التحديث مسبقاً.';
          final title = _str(m['title']);
          t.update(ref, {
            'status': accept ? 'accepted' : 'returned',
            'decision': note.trim(),
            'decisionBy': by.label,
          });
          if (!accept) {
            t.set(_p.collection('issues').doc(), {
              'text': note.trim(),
              'from': by.label,
              'time': _now(),
              'status': 'open',
              'log': <Map<String, dynamic>>[],
              'createdAt': FieldValue.serverTimestamp(),
            });
          }
          _addNotif(t, accept ? 'قبل ${by.label} تحديث $title' : 'أعاد ${by.label} تحديث $title للتعديل', _others(by));
          return null;
        });
      });

  // ---------- الملاحظات ----------
  Future<String?> addIssue(AmRole by, String text) => _run(() async {
        final e = _need(by, {AmRole.office, AmRole.owner}, 'إضافة الملاحظات من صلاحية المكتب والمالك.');
        if (e != null) return e;
        if (text.trim().isEmpty) return 'اكتب الملاحظة';
        final b = _db.batch();
        b.set(_p.collection('issues').doc(), {
          'text': text.trim(),
          'from': by.label,
          'time': _now(),
          'status': 'open',
          'log': <Map<String, dynamic>>[],
          'createdAt': FieldValue.serverTimestamp(),
        });
        _addNotif(b, 'أضاف ${by.label} ملاحظة جديدة', _others(by));
        await b.commit();
        return null;
      });

  Future<String?> resolveIssue(AmRole by, String id, String note) => _run(() async {
        final e = _need(by, {AmRole.contractor}, 'معالجة الملاحظة من صلاحية المقاول.');
        if (e != null) return e;
        if (note.trim().isEmpty) return 'اكتب ما تمت معالجته';
        final ref = _p.collection('issues').doc(id);
        return _db.runTransaction<String?>((t) async {
          final m = (await t.get(ref)).data();
          if (m == null) return 'الملاحظة غير موجودة.';
          if (m['status'] != 'open') return 'الملاحظة ليست مفتوحة.';
          t.update(ref, {
            'status': 'review',
            'log': FieldValue.arrayUnion([_Entry(by.label, 'عالج الملاحظة', note.trim(), _now()).toMap()]),
          });
          _addNotif(t, 'عالج المقاول ملاحظة وتنتظر إغلاقك', [AmRole.office]);
          return null;
        });
      });

  Future<String?> closeIssue(AmRole by, String id, bool close, String note) => _run(() async {
        final e = _need(by, {AmRole.office}, 'إغلاق الملاحظة من صلاحية المكتب الهندسي.');
        if (e != null) return e;
        if (!close && note.trim().isEmpty) return 'اكتب سبب الإعادة';
        final ref = _p.collection('issues').doc(id);
        return _db.runTransaction<String?>((t) async {
          final m = (await t.get(ref)).data();
          if (m == null) return 'الملاحظة غير موجودة.';
          if (m['status'] != 'review') return 'الملاحظة ليست قيد المراجعة.';
          t.update(ref, {
            'status': close ? 'closed' : 'open',
            'log': FieldValue.arrayUnion(
                [_Entry(by.label, close ? 'أغلق الملاحظة' : 'أعاد فتح الملاحظة', note.trim(), _now()).toMap()]),
          });
          _addNotif(t, close ? 'أُغلقت ملاحظة' : 'أُعيد فتح ملاحظة', [AmRole.owner, AmRole.contractor]);
          return null;
        });
      });
}

// ================================================================ الواجهة

/// الواجهة المشتركة. التبويب: 0 نظرة عامة، 1 العمليات/اعتماد المرحلة/تنفيذ المرحلة،
/// 2 التحديث اليومي، 3 الملاحظات، 4 المستندات.
/// الدور يُقرأ من عضوية المستخدم في المشروع.
class ProjectShell extends StatefulWidget {
  final String projectId;
  final int initialTab;

  /// يُستدعى عند الضغط على سهم الرجوع أو اسم الحساب. الافتراضي: الرجوع للشاشة السابقة.
  final VoidCallback? onBack;

  const ProjectShell({super.key, required this.projectId, this.initialTab = 0, this.onBack});

  @override
  State<ProjectShell> createState() => _ProjectShellState();
}

class _ProjectShellState extends State<ProjectShell> {
  late int _tab = widget.initialTab;
  late final _ProjectStore _store = _ProjectStore(widget.projectId);
  _IStatus? _filter;
  final _scroll = ScrollController();
  final _newNote = TextEditingController();
  final _updNotes = TextEditingController();
  double _updPct = 0;
  int _updPhotos = 0;

  AmRole get _role => _store.myRole;

  @override
  void initState() {
    super.initState();
    _store.addListener(_changed);
    _store.start();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _store.removeListener(_changed);
    _store.dispose();
    _scroll.dispose();
    _newNote.dispose();
    _updNotes.dispose();
    super.dispose();
  }

  // ---------- تنقل وإشعارات ----------
  void _go(int i) {
    setState(() => _tab = i);
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  void _back() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _toast(String m, {bool bad = false}) {
    final s = ScaffoldMessenger.of(context);
    s.hideCurrentSnackBar();
    s.showSnackBar(SnackBar(
      content: Text(m, style: const TextStyle(fontFamily: _body)),
      backgroundColor: bad ? const Color(0xFF9A3224) : _deep,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(milliseconds: 2200),
    ));
  }

  void _res(String? err, String ok) => _toast(err ?? ok, bad: err != null);

  /// ينتظر نتيجة إجراء على Firebase ثم يعرض رسالتها.
  Future<void> _resA(Future<String?> f, String ok) async {
    final err = await f;
    if (!mounted) return;
    _res(err, ok);
  }

  void _openNotifs(_Pal p) {
    final list = List<_Notif>.of(_store.notifs);
    _store.markSeen();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: p.surface,
      builder: (ctx) => SafeArea(
        child: DefaultTextStyle.merge(
          style: TextStyle(fontFamily: _body, color: p.ink, height: 1.55),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Text('الإشعارات',
                    style: TextStyle(fontFamily: _disp, fontSize: 19, fontWeight: FontWeight.w700, color: p.ink)),
                const SizedBox(height: 8),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(child: Text('لا توجد إشعارات.', style: TextStyle(color: p.muted))),
                  ),
                for (final n in list)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.notifications_none_rounded, size: 20, color: p.muted),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(n.text),
                          Text(n.time, style: TextStyle(fontSize: 12, color: p.muted)),
                        ]),
                      ),
                    ]),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// نافذة إضافة أو تعديل مرحلة. ترجع null عند الإلغاء.
  Future<({String name, String period, int weight, String desc})?> _stageDialog({_Stage? s}) {
    return showDialog<({String name, String period, int weight, String desc})>(
      context: context,
      builder: (_) => _StageDialog(stage: s, isNext: s != null && _store.next?.id == s.id),
    );
  }

  Future<void> _editStage(_Stage s) async {
    final v = await _stageDialog(s: s);
    if (v == null) return;
    _resA(_store.editStage(_role, s.id, v.name, v.period, v.weight, v.desc), 'حُفظ تعريف المرحلة');
  }

  Future<void> _addStage() async {
    final v = await _stageDialog();
    if (v == null) return;
    _resA(_store.addStage(_role, v.name, v.period, v.weight, v.desc), 'أُضيفت المرحلة');
  }

  Future<void> _confirmDelete(_Stage s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('حذف المرحلة'),
          content: Text('حذف مرحلة ${s.name}؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    _resA(_store.deleteStage(_role, s.id), 'حُذفت المرحلة');
  }

  Future<void> _addIssue() async {
    final err = await _store.addIssue(_role, _newNote.text);
    if (!mounted) return;
    if (err == null) _newNote.clear();
    _res(err, 'أُضيفت الملاحظة');
  }

  // ---------- البناء ----------
  @override
  Widget build(BuildContext context) {
    final p = _Pal(Theme.of(context).brightness == Brightness.dark);
    if (_store.loading) {
      return Scaffold(backgroundColor: p.bg, body: const Center(child: CircularProgressIndicator()));
    }
    if (_store.fatal != null) {
      return Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.error_outline_rounded, size: 40, color: p.bad.fg),
                const SizedBox(height: 12),
                Text(_store.fatal!, textAlign: TextAlign.center, style: TextStyle(fontFamily: _body, color: p.ink)),
                const SizedBox(height: 16),
                FilledButton(onPressed: _back, child: const Text('رجوع')),
              ]),
            ),
          ),
        ),
      );
    }
    final pages = <List<Widget>>[
      _overviewPage(p),
      _opsPage(p),
      _updatesPage(p),
      _issuesPage(p),
      _docsPage(p),
    ];
    final items = pages[_tab];
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: DefaultTextStyle.merge(
          style: TextStyle(fontFamily: _body, color: p.ink, height: 1.55),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TopBar(
                      p: p,
                      role: _role,
                      unread: _store.unseen(),
                      onBack: _back,
                      onBell: () => _openNotifs(p),
                    ),
                    if (_store.syncError != null) ...[
                      const SizedBox(height: 10),
                      _Note(tint: p.bad, icon: Icons.cloud_off_rounded, text: _store.syncError!),
                    ],
                    const SizedBox(height: 14),
                    _Crumb(
                      p: p,
                      name: _store.name,
                      location: _store.location,
                      status: _store.status,
                      canEdit: _role == AmRole.office,
                      onStatus: (s) => _resA(_store.setStatus(_role, s), 'تم تحديث حالة المشروع'),
                    ),
                    const SizedBox(height: 14),
                    _Hero(percent: _store.overall),
                    const SizedBox(height: 14),
                    _Tabs(p: p, role: _role, selected: _tab, issues: _store.issueBadge(), onTab: _go),
                    const SizedBox(height: 14),
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(height: 14),
                      items[i],
                    ],
                    const SizedBox(height: 18),
                    Center(
                      child: Text('متصل بـ Firebase • البيانات مشتركة بين الأجهزة.',
                          style: TextStyle(fontSize: 12.5, color: p.muted)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ================================================================ نظرة عامة

  List<Widget> _overviewPage(_Pal p) {
    final next = _store.next;
    final t = _store.tasks();
    return [
      _Card(p: p, children: [
        _CardHead(p: p, icon: Icons.flag_outlined, title: 'المطلوب منك الآن'),
        if (t.isEmpty) Text('لا يوجد إجراء مطلوب منك الآن.', style: TextStyle(color: p.muted, fontSize: 13)),
        for (final x in t)
          InkWell(
            onTap: () => _go(x.tab),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                const Directionality(
                  textDirection: TextDirection.ltr,
                  child: Icon(Icons.chevron_left_rounded, size: 20, color: _gold),
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(x.text, style: const TextStyle(fontSize: 15))),
              ]),
            ),
          ),
      ]),
      if (next != null) ...[
        _SectionHead(p: p, title: 'المرحلة القادمة', sub: 'تابع الاعتمادين قبل بدء التنفيذ'),
        _NextStage(
          p: p,
          stage: next,
          number: _store.cur + 2,
          total: _store.stages.length,
          approved: _store.both,
        ),
        _approvalsCard(p, next),
      ],
      _Card(p: p, children: [
        _CardHead(p: p, title: 'مراحل المشروع', trailing: _statusPill(p, _store.status)),
        for (var i = 0; i < _store.stages.length; i++)
          _StageRow(
            p: p,
            index: i,
            stage: _store.stages[i],
            current: _store.cur,
            progress: _store.pct,
            nextApproved: _store.both,
          ),
        Text('نسبة الإنجاز تُحتسب من آخر تحديث أرسله المقاول.', style: TextStyle(fontSize: 12.5, color: p.muted)),
      ]),
    ];
  }

  Widget _approvalsCard(_Pal p, _Stage next) {
    final techPill = switch (_store.tech) {
      _Tech.pending => _Pill(_store.requested ? 'بانتظار مراجعة المكتب' : 'بانتظار طلب المقاول', p.sand),
      _Tech.approved => _Pill('معتمد', p.ok),
      _Tech.rejected => _Pill('مرفوض', p.bad),
    };
    final ownerPill = switch (_store.owner) {
      _Owner.notSent => _Pill('بانتظار الاعتماد الفني', p.neutral),
      _Owner.pending => _Pill('بانتظار قرار المالك', p.sand),
      _Owner.approved => _Pill('موافق', p.ok),
      _Owner.rejected => _Pill('مرفوض', p.bad),
    };
    final both = _store.both;
    return _Card(p: p, children: [
      _CardHead(
        p: p,
        title: 'حالة الاعتمادات',
        trailing: Text('${_ar(_store.approvedCount)} / ${_ar(2)}', style: TextStyle(fontSize: 13, color: p.muted)),
      ),
      _ApprRow(p: p, icon: Icons.description_outlined, title: 'الاعتماد الفني', sub: 'المكتب الهندسي', pill: techPill),
      Divider(height: 1, color: p.line),
      _ApprRow(p: p, icon: Icons.person_outline_rounded, title: 'اعتماد المالك', sub: 'المالك', pill: ownerPill),
      _Note(
        tint: both ? p.ok : p.sand,
        icon: both ? Icons.check_rounded : Icons.lock_outline_rounded,
        text: both
            ? 'اكتمل الاعتمادان. يمكن للمقاول بدء ${next.name}.'
            : 'لا تبدأ أي مرحلة قبل اعتماد المكتب الهندسي والمالك معاً. موافقة المالك لا تحل محل المراجعة الفنية.',
      ),
    ]);
  }

  Widget _statusPill(_Pal p, _PStatus s) => switch (s) {
        _PStatus.inProgress => _Pill('قيد التنفيذ', p.info),
        _PStatus.stopped => _Pill('متوقف', p.bad),
        _PStatus.completed => _Pill('مكتمل', p.ok),
      };

  // ================================================================ العمليات / اعتماد المرحلة / تنفيذ المرحلة

  Widget _logCard(_Pal p) => _Card(p: p, children: [
        _CardHead(p: p, title: 'سجل القرارات'),
        for (final e in _store.log.reversed.take(30)) _LogItem(p: p, e: e),
      ]);

  List<Widget> _scopeFiles(_Pal p) => [
        for (final f in _store.docs.where((d) => d.cat == 'مخطط' || d.cat == 'فحص'))
          _FileRow(p: p, name: f.name, sub: '${f.cat} • ${f.size}'),
      ];

  List<Widget> _opsPage(_Pal p) {
    final next = _store.next;
    if (next == null) {
      return [
        _Card(p: p, children: [
          _CardHead(p: p, title: 'اكتملت جميع المراحل'),
          Text('لا توجد مرحلة قادمة تحتاج اعتماداً.', style: TextStyle(color: p.muted, fontSize: 13)),
          if (_role == AmRole.office)
            OutlinedButton.icon(
              onPressed: _addStage,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('إضافة مرحلة'),
            ),
        ]),
        if (_store.log.isNotEmpty) _logCard(p),
      ];
    }
    final stageCard = _NextStage(
      p: p,
      stage: next,
      number: _store.cur + 2,
      total: _store.stages.length,
      approved: _store.both,
      onEdit: (_role == AmRole.office && !_store.both && _store.active) ? () => _editStage(next) : null,
    );
    return switch (_role) {
      AmRole.owner => _ownerOps(p, next, stageCard),
      AmRole.contractor => _contractorOps(p, next, stageCard),
      AmRole.office => _officeOps(p, next, stageCard),
    };
  }

  List<Widget> _ownerOps(_Pal p, _Stage next, Widget stageCard) {
    final ownerPill = switch (_store.owner) {
      _Owner.notSent => _Pill('لم يصل بعد', p.neutral),
      _Owner.pending => _Pill('بانتظار قرارك', p.sand),
      _Owner.approved => _Pill('وافقت', p.ok),
      _Owner.rejected => _Pill('رفضت', p.bad),
    };
    return [
      stageCard,
      _Card(p: p, children: [
        _CardHead(p: p, icon: Icons.description_outlined, title: 'طلب اعتماد المرحلة', trailing: ownerPill),
        if (_store.owner == _Owner.notSent)
          Text('يصلك الطلب بعد أن يطلب المقاول اعتماد المرحلة ويعتمدها المكتب الهندسي فنياً.',
              style: TextStyle(fontSize: 13, color: p.muted))
        else ...[
          Text('اطلع على النطاق وسجّل قرارك عند وصول الطلب.', style: TextStyle(fontSize: 13, color: p.muted)),
          ..._scopeFiles(p),
        ],
        if (_store.owner == _Owner.pending)
          _DecisionBox(
            p: p,
            label: 'ملاحظة القرار',
            hint: 'مطلوبة عند الرفض',
            approve: 'موافقة على المرحلة',
            reject: 'رفض مع ملاحظة',
            onApprove: (n) => _resA(_store.ownerDecide(_role, true, n), 'تمت الموافقة'),
            onReject: (n) => _resA(_store.ownerDecide(_role, false, n), 'سُجّل الرفض'),
          ),
      ]),
      _approvalsCard(p, next),
      if (_store.log.isNotEmpty) _logCard(p),
    ];
  }

  List<Widget> _contractorOps(_Pal p, _Stage next, Widget stageCard) {
    final curStage = _store.curStage!;
    final ready = _store.both;
    final msg = ready
        ? (_store.pct >= 100
            ? 'اكتمل الاعتمادان وأنهيت أعمال المرحلة الحالية. يمكنك البدء.'
            : 'اكتمل الاعتمادان، لكن أنهِ أعمال المرحلة الحالية (١٠٠٪) أولاً بتحديث يومي.')
        : 'لا تبدأ المرحلة قبل اعتماد المكتب الهندسي والمالك معاً.';
    return [
      _Card(p: p, children: [
        _CardHead(p: p, icon: Icons.construction_rounded, title: 'المرحلة الحالية', trailing: _statusPill(p, _store.status)),
        Text(curStage.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        Text(_ar(curStage.period), style: TextStyle(fontSize: 12.5, color: p.muted)),
        Row(children: [
          Expanded(child: Text('إنجاز المرحلة', style: TextStyle(fontSize: 13, color: p.muted))),
          Text('${_ar(_store.pct)}%', style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        _Bar(p: p, value: _store.pct / 100),
      ]),
      stageCard,
      _Card(p: p, children: [
        _CardHead(p: p, icon: Icons.fact_check_outlined, title: 'طلب اعتماد المرحلة القادمة'),
        if (!_store.requested) ...[
          Text('اطلب اعتماد المرحلة القادمة ليراجعها المكتب الهندسي ثم المالك.',
              style: TextStyle(fontSize: 13, color: p.muted)),
          FilledButton(
            style: _filledStyle(p),
            onPressed: () => _resA(_store.requestApproval(_role), 'أُرسل طلب الاعتماد'),
            child: const Text('طلب اعتماد المرحلة'),
          ),
        ] else
          _Note(tint: p.info, icon: Icons.schedule_rounded, text: 'أُرسل الطلب. تابع حالة الاعتمادين أدناه.'),
      ]),
      _Card(p: p, children: [
        _CardHead(p: p, icon: Icons.play_arrow_rounded, title: 'بدء المرحلة القادمة'),
        _Note(
            tint: ready && _store.pct >= 100 ? p.ok : p.sand,
            icon: ready ? Icons.check_rounded : Icons.lock_outline_rounded,
            text: msg),
        FilledButton(
          style: _filledStyle(p),
          onPressed: ready ? () => _resA(_store.startNext(_role), 'بدأت مرحلة ${next.name}') : null,
          child: Text('بدء ${next.name}'),
        ),
      ]),
      _approvalsCard(p, next),
      if (_store.log.isNotEmpty) _logCard(p),
    ];
  }

  List<Widget> _officeOps(_Pal p, _Stage next, Widget stageCard) {
    final techPill = switch (_store.tech) {
      _Tech.pending => _Pill(_store.requested ? 'بانتظار المراجعة' : 'بانتظار طلب المقاول', p.sand),
      _Tech.approved => _Pill('معتمد فنياً', p.ok),
      _Tech.rejected => _Pill('مرفوض', p.bad),
    };
    final ownerMsg = switch (_store.owner) {
      _Owner.notSent => '',
      _Owner.pending => 'اعتُمدت فنياً. بقي اعتماد المالك.',
      _Owner.approved => 'وافق المالك على المرحلة.',
      _Owner.rejected => 'رفض المالك المرحلة. عدّل التعريف ثم أعد المراجعة.',
    };
    final upcoming = [for (var i = _store.cur + 1; i < _store.stages.length; i++) _store.stages[i]];
    return [
      stageCard,
      _Card(p: p, children: [
        _CardHead(p: p, icon: Icons.description_outlined, title: 'مراجعة الاعتماد الفني', trailing: techPill),
        if (!_store.requested)
          Text('تُفعَّل المراجعة بعد أن يطلب المقاول اعتماد هذه المرحلة.', style: TextStyle(fontSize: 13, color: p.muted))
        else ...[
          Text('راجع ملفات نطاق المرحلة ثم اعتمدها أو ارفضها مع السبب.', style: TextStyle(fontSize: 13, color: p.muted)),
          ..._scopeFiles(p),
        ],
        if (_store.requested && _store.tech == _Tech.pending)
          _DecisionBox(
            p: p,
            label: 'ملاحظة القرار',
            hint: 'مطلوبة عند الرفض',
            approve: 'اعتماد فني',
            reject: 'رفض مع ملاحظة',
            onApprove: (n) => _resA(_store.techDecide(_role, true, n), 'تم الاعتماد الفني'),
            onReject: (n) => _resA(_store.techDecide(_role, false, n), 'سُجّل الرفض'),
          ),
        if (_store.tech == _Tech.approved)
          _Note(
              tint: _store.owner == _Owner.approved ? p.ok : p.sand,
              icon: _store.owner == _Owner.approved ? Icons.check_rounded : Icons.schedule_rounded,
              text: ownerMsg),
      ]),
      _Card(p: p, children: [
        _CardHead(p: p, icon: Icons.account_tree_outlined, title: 'تعريف المراحل القادمة'),
        Text('عدّل المراحل القادمة أو أضف مراحل جديدة.', style: TextStyle(fontSize: 13, color: p.muted)),
        for (var i = 0; i < upcoming.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(upcoming[i].name, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4)),
                  Text('${_ar(upcoming[i].period)} • الوزن ${_ar(upcoming[i].weight)}٪',
                      style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.4)),
                ]),
              ),
              IconButton(
                tooltip: 'تعديل',
                onPressed: _store.active ? () => _editStage(upcoming[i]) : null,
                icon: Icon(Icons.edit_outlined, size: 20, color: p.brand),
              ),
              if (i > 0)
                IconButton(
                  tooltip: 'حذف',
                  onPressed: _store.active ? () => _confirmDelete(upcoming[i]) : null,
                  icon: Icon(Icons.delete_outline_rounded, size: 20, color: p.bad.fg),
                ),
            ]),
          ),
        OutlinedButton.icon(
          onPressed: _store.active ? _addStage : null,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('إضافة مرحلة'),
        ),
      ]),
      _approvalsCard(p, next),
      if (_store.log.isNotEmpty) _logCard(p),
    ];
  }

  // ================================================================ التحديث اليومي

  List<Widget> _updatesPage(_Pal p) {
    final sliderVal = (_updPct < _store.pct ? _store.pct.toDouble() : _updPct).clamp(0.0, 100.0).toDouble();
    return [
      if (_role == AmRole.contractor)
        _Card(p: p, children: [
          _CardHead(p: p, icon: Icons.edit_note_rounded, title: 'إرسال تحديث يومي'),
          Text(_store.curStage?.name ?? '', style: TextStyle(fontSize: 13, color: p.muted)),
          Row(children: [
            Expanded(child: Text('نسبة الإنجاز', style: TextStyle(fontSize: 13, color: p.muted))),
            Text('${_ar(sliderVal.round())}%', style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          Slider(
            value: sliderVal,
            min: 0,
            max: 100,
            divisions: 100,
            activeColor: p.brand,
            onChanged: (v) => setState(() => _updPct = v),
          ),
          Text('ملاحظات العمل', style: TextStyle(fontSize: 13, color: p.muted)),
          TextField(controller: _updNotes, minLines: 3, maxLines: 6, decoration: _inputDeco(p, 'ما الذي أُنجز اليوم؟')),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (var i = 0; i < _updPhotos; i++)
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: p.brand.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                child: Icon(Icons.image_outlined, color: p.brand),
              ),
            OutlinedButton.icon(
              onPressed: _updPhotos >= 6 ? null : () => setState(() => _updPhotos++),
              icon: const Icon(Icons.add_a_photo_outlined, size: 18),
              label: const Text('إضافة صورة'),
            ),
          ]),
          Text('الصور هنا تجريبية. الرفع الفعلي يُضاف عند ربط التخزين.', style: TextStyle(fontSize: 12.5, color: p.muted)),
          FilledButton.icon(
            style: _filledStyle(p),
            onPressed: () async {
              final err = await _store.submitUpdate(
                  _role, _store.curStage?.name ?? '', sliderVal.round(), _updNotes.text, _updPhotos);
              if (!mounted) return;
              if (err == null) {
                _updNotes.clear();
                setState(() {
                  _updPhotos = 0;
                  _updPct = _store.pct.toDouble();
                });
              }
              _res(err, 'أُرسل التحديث للمراجعة');
            },
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('إرسال التحديث'),
          ),
        ]),
      _SectionHead(p: p, title: 'التحديثات', sub: 'مرتبة من الأحدث إلى الأقدم'),
      if (_store.updates.isEmpty) _Empty(p: p, text: 'لا توجد تحديثات بعد.'),
      for (final u in _store.updates) _updateCard(p, u),
    ];
  }

  Widget _updateCard(_Pal p, _Upd u) {
    final pill = switch (u.status) {
      _UStatus.review => _Pill('بانتظار المراجعة', p.sand),
      _UStatus.accepted => _Pill('مقبول', p.ok),
      _UStatus.returned => _Pill('أُعيد للتعديل', p.bad),
    };
    return _Card(p: p, children: [
      _CardHead(p: p, title: u.title, trailing: pill),
      Text('${u.time} • ${_ar(u.photos)} صورة', style: TextStyle(fontSize: 12.5, color: p.muted)),
      if (u.photos > 0)
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < u.photos; i++)
            Container(
              width: 104,
              height: 78,
              decoration: BoxDecoration(color: p.brand.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
              child: Icon(Icons.image_outlined, color: p.brand),
            ),
        ]),
      _Quote(p: p, text: u.notes),
      Column(children: [
        Row(children: [
          Expanded(child: Text('إنجاز الأعمال', style: TextStyle(fontSize: 13, color: p.muted))),
          Text('${_ar(u.pct)}%', style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 4),
        _Bar(p: p, value: u.pct / 100),
      ]),
      if (u.status == _UStatus.returned)
        _Note(tint: p.bad, icon: Icons.flag_outlined, text: 'أعاد ${u.decisionBy} التحديث: ${u.decision}'),
      if (u.status == _UStatus.accepted)
        _Note(
          tint: p.ok,
          icon: Icons.check_rounded,
          text: 'قبل ${u.decisionBy.isEmpty ? 'المكتب الهندسي' : u.decisionBy} التحديث${u.decision.isEmpty ? '' : ': ${u.decision}'}',
        ),
      if (u.status == _UStatus.review && _role == AmRole.contractor)
        _Note(tint: p.info, icon: Icons.schedule_rounded, text: 'بانتظار مراجعة المكتب الهندسي أو المالك.'),
      if (u.status == _UStatus.review && _role != AmRole.contractor)
        _DecisionBox(
          p: p,
          label: 'ملاحظتك على التحديث',
          hint: 'مطلوبة عند الإرجاع للتعديل',
          approve: 'قبول التحديث',
          reject: 'إرجاع للتعديل',
          onApprove: (n) => _resA(_store.reviewUpdate(_role, u.id, true, n), 'قُبل التحديث'),
          onReject: (n) => _resA(_store.reviewUpdate(_role, u.id, false, n), 'أُعيد التحديث وأُضيفت ملاحظة'),
        ),
    ]);
  }

  // ================================================================ الملاحظات

  List<Widget> _issuesPage(_Pal p) {
    final filters = <(String, _IStatus?)>[
      ('الكل', null),
      ('مفتوحة', _IStatus.open),
      ('قيد المراجعة', _IStatus.review),
      ('مغلقة', _IStatus.closed),
    ];
    final list = _store.issues.where((i) => _filter == null || i.status == _filter).toList();
    return [
      if (_role != AmRole.contractor)
      _Card(p: p, children: [
        _CardHead(p: p, title: 'إضافة ملاحظة'),
        Text(_role == AmRole.office ? 'ملاحظة هندسية' : 'ملاحظة المالك', style: TextStyle(fontSize: 13, color: p.muted)),
        TextField(
          controller: _newNote,
          minLines: 3,
          maxLines: 6,
          decoration: _inputDeco(p, 'اكتب ما تلاحظه على الأعمال'),
        ),
        FilledButton.icon(
          style: _filledStyle(p),
          onPressed: _addIssue,
          icon: const Icon(Icons.add_rounded, size: 20),
          label: const Text('إضافة الملاحظة'),
        ),
      ]),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final f in filters)
          ChoiceChip(
            label: Text(f.$1),
            selected: _filter == f.$2,
            onSelected: (_) => setState(() => _filter = f.$2),
          ),
      ]),
      if (list.isEmpty) _Empty(p: p, text: 'لا توجد ملاحظات في هذه الفئة.'),
      for (final i in list) _issueCard(p, i),
    ];
  }

  Widget _issueCard(_Pal p, _Iss i) {
    final pill = switch (i.status) {
      _IStatus.open => _Pill('مفتوحة', p.sand),
      _IStatus.review => _Pill('قيد المراجعة', p.info),
      _IStatus.closed => _Pill('مغلقة', p.ok),
    };
    return _Card(p: p, children: [
      _CardHead(p: p, title: 'ملاحظة ${_ar(i.no)}', trailing: pill),
      Text('${i.from} • ${i.time}', style: TextStyle(fontSize: 12.5, color: p.muted)),
      _Quote(p: p, text: i.text),
      for (final e in i.log) _LogItem(p: p, e: e),
      if (i.status == _IStatus.open && _role == AmRole.contractor)
        _ResolveBox(
          p: p,
          onSubmit: (n) => _resA(_store.resolveIssue(_role, i.id, n), 'أُرسلت المعالجة لمراجعة المكتب'),
        ),
      if (i.status == _IStatus.open && _role != AmRole.contractor)
        _Note(tint: p.info, icon: Icons.schedule_rounded, text: 'بانتظار معالجة المقاول.'),
      if (i.status == _IStatus.review && _role == AmRole.office)
        _DecisionBox(
          p: p,
          label: 'ملاحظة الإغلاق أو سبب الإعادة',
          hint: 'مطلوبة عند إعادة الفتح',
          approve: 'إغلاق الملاحظة',
          reject: 'إعادة فتحها',
          onApprove: (n) => _resA(_store.closeIssue(_role, i.id, true, n), 'أُغلقت الملاحظة'),
          onReject: (n) => _resA(_store.closeIssue(_role, i.id, false, n), 'أُعيد فتح الملاحظة'),
        ),
      if (i.status == _IStatus.review && _role != AmRole.office)
        _Note(tint: p.info, icon: Icons.schedule_rounded, text: 'تنتظر إغلاق المكتب الهندسي بعد التحقق الفني.'),
    ]);
  }

  // ================================================================ المستندات

  List<Widget> _docsPage(_Pal p) {
    final docs = _store.docs;
    return [
      _Card(p: p, children: [
        _CardHead(p: p, title: 'مستندات المشروع', trailing: Text(_ar(docs.length), style: TextStyle(color: p.muted))),
        for (var i = 0; i < docs.length; i++) ...[
          if (i > 0) Divider(height: 1, color: p.line),
          _FileRow(p: p, name: docs[i].name, sub: '${docs[i].cat} • ${docs[i].size} • ${docs[i].by} • ${docs[i].time}'),
        ],
        Text('رفع المستندات يُضاف عند ربط التخزين.', style: TextStyle(fontSize: 12.5, color: p.muted)),
      ]),
    ];
  }
}

// ---------------------------------------------------------------- الألوان

const _gold = Color(0xFFD2AA55);
const _deep = Color(0xFF133C2D);

class _Tint {
  final Color bg;
  final Color fg;
  const _Tint(this.bg, this.fg);
}

class _Pal {
  final bool dark;
  _Pal(this.dark);
  Color get bg => dark ? const Color(0xFF0F1612) : const Color(0xFFEDEFE6);
  Color get surface => dark ? const Color(0xFF17211B) : Colors.white;
  Color get field => dark ? const Color(0xFF111A15) : const Color(0xFFF6F7F1);
  Color get line => dark ? const Color(0xFFD9DED2).withOpacity(0.16) : const Color(0xFFD9DED2);
  Color get ink => dark ? const Color(0xFFE8EEE6) : const Color(0xFF16231C);
  Color get muted => dark ? const Color(0xFF97A59B) : const Color(0xFF64716A);
  Color get brand => dark ? const Color(0xFF44A07A) : const Color(0xFF1D5B44);
  Color get onBrand => dark ? const Color(0xFF06140E) : Colors.white;
  _Tint get sand => dark ? const _Tint(Color(0xFF3A311A), Color(0xFFE6CF8A)) : const _Tint(Color(0xFFF4EBD0), Color(0xFF6B4F10));
  _Tint get ok => dark ? const _Tint(Color(0xFF1D3A29), Color(0xFF8FD2A5)) : const _Tint(Color(0xFFDCEEDF), Color(0xFF1C6A3E));
  _Tint get bad => dark ? const _Tint(Color(0xFF3E1F1A), Color(0xFFF0A89B)) : const _Tint(Color(0xFFF6DEDA), Color(0xFF9A3224));
  _Tint get info => dark ? const _Tint(Color(0xFF1C3040), Color(0xFF9CC6E0)) : const _Tint(Color(0xFFDCE9F0), Color(0xFF1F4E6B));
  _Tint get neutral => dark ? const _Tint(Color(0xFF222D26), Color(0xFFA8B5AC)) : const _Tint(Color(0xFFE6E9E0), Color(0xFF55615A));
}

InputDecoration _inputDeco(_Pal p, String hint) {
  final b = OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: p.line));
  return InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: p.field,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: b,
    enabledBorder: b,
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: p.brand, width: 1.6)),
  );
}

ButtonStyle _filledStyle(_Pal p) => FilledButton.styleFrom(
      backgroundColor: p.brand,
      foregroundColor: p.onBrand,
      minimumSize: const Size.fromHeight(48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      textStyle: const TextStyle(fontFamily: _body, fontWeight: FontWeight.w600, fontSize: 15),
    );

// ---------------------------------------------------------------- مكونات صغيرة

class _Pill extends StatelessWidget {
  final String text;
  final _Tint tint;
  const _Pill(this.text, this.tint);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(color: tint.bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(color: tint.fg, fontSize: 12, fontWeight: FontWeight.w500, height: 1.5)),
      );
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
      width: double.infinity,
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

class _CardHead extends StatelessWidget {
  final _Pal p;
  final String title;
  final IconData? icon;
  final Widget? trailing;
  const _CardHead({required this.p, required this.title, this.icon, this.trailing});
  @override
  Widget build(BuildContext context) => Row(children: [
        if (icon != null) ...[
          Icon(icon, size: 20, color: p.brand),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(title,
              style: TextStyle(fontFamily: _disp, fontSize: 15, fontWeight: FontWeight.w600, height: 1.5, color: p.ink)),
        ),
        if (trailing != null) trailing!,
      ]);
}

class _SectionHead extends StatelessWidget {
  final _Pal p;
  final String title;
  final String sub;
  const _SectionHead({required this.p, required this.title, required this.sub});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontFamily: _disp, fontSize: 19, fontWeight: FontWeight.w700, height: 1.4, color: p.ink)),
        Text(sub, style: TextStyle(fontSize: 13, color: p.muted)),
      ]);
}

class _Empty extends StatelessWidget {
  final _Pal p;
  final String text;
  const _Empty({required this.p, required this.text});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(18),
        child: Center(child: Text(text, style: TextStyle(color: p.muted))),
      );
}

class _Note extends StatelessWidget {
  final _Tint tint;
  final IconData icon;
  final String text;
  const _Note({required this.tint, required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: tint.bg, borderRadius: BorderRadius.circular(10)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 18, color: tint.fg)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: tint.fg, fontSize: 13, height: 1.55))),
        ]),
      );
}

class _Quote extends StatelessWidget {
  final _Pal p;
  final String text;
  const _Quote({required this.p, required this.text});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsetsDirectional.only(start: 10),
        decoration: BoxDecoration(
          border: BorderDirectional(start: BorderSide(color: p.line, width: 3)),
        ),
        child: Text(text, style: const TextStyle(height: 1.6)),
      );
}

class _Bar extends StatelessWidget {
  final _Pal p;
  final double value;
  const _Bar({required this.p, required this.value});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          minHeight: 6,
          backgroundColor: p.line,
          valueColor: AlwaysStoppedAnimation(p.brand),
        ),
      );
}

class _FileRow extends StatelessWidget {
  final _Pal p;
  final String name;
  final String sub;
  const _FileRow({required this.p, required this.name, required this.sub});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Icon(Icons.description_outlined, size: 20, color: p.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4)),
              Text(sub, style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.4)),
            ]),
          ),
        ]),
      );
}

class _LogItem extends StatelessWidget {
  final _Pal p;
  final _Entry e;
  const _LogItem({required this.p, required this.e});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(text: e.by, style: const TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: ' ${e.what}'),
          ]),
          style: const TextStyle(fontSize: 13),
        ),
        if (e.note.isNotEmpty) _Quote(p: p, text: e.note),
        Text(e.time, style: TextStyle(fontSize: 12, color: p.muted)),
      ]);
}

class _ApprRow extends StatelessWidget {
  final _Pal p;
  final IconData icon;
  final String title;
  final String sub;
  final Widget pill;
  const _ApprRow({required this.p, required this.icon, required this.title, required this.sub, required this.pill});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Icon(icon, size: 20, color: p.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4)),
              Text(sub, style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.4)),
            ]),
          ),
          const SizedBox(width: 8),
          pill,
        ]),
      );
}

/// حقل ملاحظة مع زري قرار. تحقق الملاحظة المطلوبة يتم في المخزن.
class _DecisionBox extends StatefulWidget {
  final _Pal p;
  final String label;
  final String hint;
  final String approve;
  final String reject;
  final void Function(String note) onApprove;
  final void Function(String note) onReject;
  const _DecisionBox({
    required this.p,
    required this.label,
    required this.hint,
    required this.approve,
    required this.reject,
    required this.onApprove,
    required this.onReject,
  });
  @override
  State<_DecisionBox> createState() => _DecisionBoxState();
}

class _DecisionBoxState extends State<_DecisionBox> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(widget.label, style: TextStyle(fontSize: 13, color: p.muted)),
      const SizedBox(height: 4),
      TextField(controller: _c, minLines: 2, maxLines: 4, decoration: _inputDeco(p, widget.hint)),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: FilledButton(
            style: _filledStyle(p),
            onPressed: () => widget.onApprove(_c.text),
            child: Text(widget.approve),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: p.bad.fg,
              minimumSize: const Size.fromHeight(48),
              side: BorderSide(color: p.bad.fg.withOpacity(0.4)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              textStyle: const TextStyle(fontFamily: _body, fontWeight: FontWeight.w600, fontSize: 15),
            ),
            onPressed: () => widget.onReject(_c.text),
            child: Text(widget.reject),
          ),
        ),
      ]),
    ]);
  }
}

/// حقل وصف المعالجة مع زر إرسال (للمقاول).
class _ResolveBox extends StatefulWidget {
  final _Pal p;
  final void Function(String note) onSubmit;
  const _ResolveBox({required this.p, required this.onSubmit});
  @override
  State<_ResolveBox> createState() => _ResolveBoxState();
}

class _ResolveBoxState extends State<_ResolveBox> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('ما الذي تمت معالجته؟', style: TextStyle(fontSize: 13, color: p.muted)),
      const SizedBox(height: 4),
      TextField(controller: _c, minLines: 2, maxLines: 4, decoration: _inputDeco(p, 'اشرح المعالجة')),
      const SizedBox(height: 10),
      FilledButton(
        style: _filledStyle(p),
        onPressed: () => widget.onSubmit(_c.text),
        child: const Text('تمت المعالجة، أرسل للمراجعة'),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- الشريط العلوي

class _TopBar extends StatelessWidget {
  final _Pal p;
  final AmRole role;
  final int unread;
  final VoidCallback? onBack;
  final VoidCallback onBell;
  const _TopBar({required this.p, required this.role, required this.unread, required this.onBell, this.onBack});

  Widget _circle(Widget child, VoidCallback? onTap) => InkResponse(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.surface,
            border: Border.all(color: p.line),
          ),
          child: child,
        ),
      );

  void _back(BuildContext context) {
    if (onBack != null) {
      onBack!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      _circle(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Icon(Icons.chevron_right_rounded, size: 22, color: p.ink),
        ),
        () => _back(context),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: InkWell(
          onTap: () => _back(context),
          borderRadius: BorderRadius.circular(8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('حسابي',
                style: TextStyle(fontFamily: _disp, fontSize: 16, fontWeight: FontWeight.w700, height: 1.5, color: p.ink)),
            Text('${role.label} • المشاريع', style: TextStyle(fontSize: 13, color: p.muted, height: 1.4)),
          ]),
        ),
      ),
      Stack(clipBehavior: Clip.none, children: [
        _circle(Icon(Icons.notifications_none_rounded, size: 22, color: p.ink), onBell),
        if (unread > 0)
          PositionedDirectional(
            top: -3,
            start: -3,
            child: Container(
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFF9A3224), borderRadius: BorderRadius.circular(9)),
              child: Text('$unread', style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.3)),
            ),
          ),
      ]),
    ]);
  }
}

class _Crumb extends StatelessWidget {
  final _Pal p;
  final String name;
  final String location;
  final _PStatus status;
  final bool canEdit;
  final void Function(_PStatus) onStatus;
  const _Crumb({
    required this.p,
    required this.name,
    required this.location,
    required this.status,
    required this.canEdit,
    required this.onStatus,
  });

  @override
  Widget build(BuildContext context) {
    const labels = {
      _PStatus.inProgress: 'قيد التنفيذ',
      _PStatus.stopped: 'متوقف',
      _PStatus.completed: 'مكتمل',
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('مشاريعي / $name', style: TextStyle(fontSize: 12.5, color: p.muted)),
      Text(name, style: TextStyle(fontFamily: _disp, fontSize: 26, fontWeight: FontWeight.w700, height: 1.4, color: p.ink)),
      if (location.isNotEmpty) Text(location, style: TextStyle(fontSize: 13, color: p.muted)),
      if (canEdit) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final e in labels.entries)
            ChoiceChip(label: Text(e.value), selected: status == e.key, onSelected: (_) => onStatus(e.key)),
        ]),
      ],
    ]);
  }
}

// ---------------------------------------------------------------- الغلاف المرسوم

class _Hero extends StatelessWidget {
  final int percent;
  const _Hero({required this.percent});
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 400 / 170,
        child: Stack(fit: StackFit.expand, children: [
          CustomPaint(painter: _SitePainter()),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 26, 14, 12),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00081E14), Color(0xD1081E14)],
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('الإنجاز الكلي للمشروع',
                      style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.4)),
                  Text('$percent%',
                      style: const TextStyle(
                          fontFamily: _disp, color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700, height: 1.1)),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _SitePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 400, size.height / 170);
    const rect = Rect.fromLTWH(0, 0, 400, 170);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB9CDC3), Color(0xFFE4E7DA)],
        ).createShader(rect),
    );
    canvas.drawRect(const Rect.fromLTWH(0, 140, 400, 30), Paint()..color = const Color(0xFF8A7F6A));
    canvas.drawRect(const Rect.fromLTWH(60, 34, 250, 9), Paint()..color = const Color(0xFF9A9A93));
    canvas.drawRect(const Rect.fromLTWH(60, 43, 250, 3), Paint()..color = const Color(0xFF6B5D4D));

    final col = Paint()..color = const Color(0xFF8D8D86);
    final bar = Paint()
      ..color = const Color(0xFF5B4A3C)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    for (final x in [66.0, 128.0, 190.0, 252.0, 300.0]) {
      canvas.drawRect(Rect.fromLTWH(x, 46, 14, 94), col);
      canvas.drawLine(Offset(x + 3, 30), Offset(x + 3, 46), bar);
      canvas.drawLine(Offset(x + 8, 26), Offset(x + 8, 46), bar);
      canvas.drawLine(Offset(x + 12, 30), Offset(x + 12, 46), bar);
    }
    final brace = Paint()
      ..color = const Color(0xB3C0A66A)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    for (final x in [60.0, 120.0, 180.0, 240.0]) {
      canvas.drawLine(Offset(x, 140), Offset(x + 60, 46), brace);
    }
    final gold = Paint()..color = _gold;
    canvas.drawRect(const Rect.fromLTWH(330, 20, 4, 120), gold);
    canvas.drawRect(const Rect.fromLTWH(290, 20, 76, 4), gold);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------- التبويبات

class _Tabs extends StatelessWidget {
  final _Pal p;
  final AmRole role;
  final int selected;
  final int issues;
  final void Function(int) onTab;
  const _Tabs({required this.p, required this.role, required this.selected, required this.issues, required this.onTab});

  @override
  Widget build(BuildContext context) {
    final names = ['نظرة عامة', role.opsTab, 'التحديث اليومي', 'الملاحظات', 'المستندات'];
    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (var i = 0; i < names.length; i++)
            InkWell(
              onTap: () => onTab(i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: i == selected ? p.brand : Colors.transparent, width: 3),
                  ),
                ),
                child: Row(children: [
                  Text(names[i],
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: i == selected ? FontWeight.w600 : FontWeight.w400,
                        color: i == selected ? p.brand : p.muted,
                      )),
                  if (i == 3 && issues > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: p.sand.bg, borderRadius: BorderRadius.circular(9)),
                      child: Text('$issues', style: TextStyle(fontSize: 11, color: p.sand.fg, height: 1.3)),
                    ),
                  ],
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- المرحلة القادمة

class _NextStage extends StatelessWidget {
  final _Pal p;
  final _Stage stage;
  final int number;
  final int total;
  final bool approved;
  final VoidCallback? onEdit;
  const _NextStage({
    required this.p,
    required this.stage,
    required this.number,
    required this.total,
    required this.approved,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final soft = const Color(0xFFF1F5EE).withOpacity(0.7);
    const ink = Color(0xFFF1F5EE);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: _deep, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('المرحلة ${_ar('$number / $total')}', style: TextStyle(color: soft, fontSize: 13)),
          ),
          _Pill(approved ? 'معتمدة' : 'بانتظار الاعتماد',
              approved ? const _Tint(Color(0xFFDCEEDF), Color(0xFF1C6A3E)) : const _Tint(_gold, Color(0xFF2B2208))),
        ]),
        const SizedBox(height: 10),
        Text(stage.name,
            style: const TextStyle(fontFamily: _disp, color: ink, fontSize: 19, fontWeight: FontWeight.w700, height: 1.4)),
        const SizedBox(height: 10),
        if (stage.desc.isNotEmpty) Text(stage.desc, style: TextStyle(color: soft, fontSize: 13)),
        const SizedBox(height: 10),
        Wrap(spacing: 24, runSpacing: 8, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('المدة المخططة', style: TextStyle(color: soft, fontSize: 12)),
            Text(_ar(stage.period), style: const TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('بداية التنفيذ', style: TextStyle(color: soft, fontSize: 12)),
            const Text('بعد اكتمال الاعتمادين', style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
        ]),
        if (onEdit != null) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(46),
              side: const BorderSide(color: Colors.white54),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              textStyle: const TextStyle(fontFamily: _body, fontWeight: FontWeight.w600, fontSize: 15),
            ),
            onPressed: onEdit,
            child: const Text('تعديل تعريف المرحلة'),
          ),
        ],
      ]),
    );
  }
}

// ---------------------------------------------------------------- قائمة المراحل

class _StageRow extends StatelessWidget {
  final _Pal p;
  final int index;
  final _Stage stage;
  final int current;
  final int progress;
  final bool nextApproved;
  const _StageRow({
    required this.p,
    required this.index,
    required this.stage,
    required this.current,
    required this.progress,
    required this.nextApproved,
  });

  @override
  Widget build(BuildContext context) {
    final done = index < current;
    final cur = index == current;
    final upcoming = index > current;
    Widget? pill;
    if (done) {
      pill = _Pill('مكتملة', p.ok);
    } else if (cur) {
      pill = _Pill('قيد التنفيذ', p.info);
    } else if (index == current + 1) {
      pill = nextApproved ? _Pill('معتمدة', p.ok) : _Pill('بانتظار الاعتماد', p.sand);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 24,
          height: 24,
          margin: const EdgeInsets.only(top: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? p.brand : p.surface,
            border: Border.all(color: (done || cur) ? p.brand : p.line, width: 2),
          ),
          child: done
              ? Icon(Icons.check_rounded, size: 14, color: p.onBrand)
              : Text(_ar(index + 1), style: TextStyle(fontSize: 11, height: 1.2, color: cur ? p.brand : p.muted)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(stage.name,
                style: TextStyle(fontWeight: FontWeight.w600, height: 1.4, color: upcoming ? p.muted : p.ink)),
            Text(_ar(stage.period), style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.45)),
            if (cur) ...[
              const SizedBox(height: 6),
              _Bar(p: p, value: progress / 100),
            ],
          ]),
        ),
        if (pill != null) ...[const SizedBox(width: 8), pill],
      ]),
    );
  }
}


/// نافذة تعريف المرحلة. حقول الكتابة داخل الـ State لتُتلف بعد إغلاق النافذة تماماً.
class _StageDialog extends StatefulWidget {
  final _Stage? stage;
  final bool isNext;
  const _StageDialog({required this.stage, required this.isNext});

  @override
  State<_StageDialog> createState() => _StageDialogState();
}

class _StageDialogState extends State<_StageDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.stage?.name ?? '');
  late final TextEditingController _period = TextEditingController(text: widget.stage?.period ?? '');
  late final TextEditingController _weight = TextEditingController(text: '${widget.stage?.weight ?? 10}');
  late final TextEditingController _desc = TextEditingController(text: widget.stage?.desc ?? '');

  @override
  void dispose() {
    _name.dispose();
    _period.dispose();
    _weight.dispose();
    _desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text(widget.stage == null ? 'إضافة مرحلة' : 'تعديل تعريف المرحلة'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'اسم المرحلة')),
            TextField(controller: _period, decoration: const InputDecoration(labelText: 'المدة المخططة')),
            TextField(
              controller: _weight,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'الوزن من المشروع (١ إلى ١٠٠)'),
            ),
            TextField(controller: _desc, minLines: 2, maxLines: 5, decoration: const InputDecoration(labelText: 'الوصف')),
            if (widget.isNext) ...[
              const SizedBox(height: 8),
              const Text('الحفظ يعيد الاعتمادين إلى بداية المراجعة.', style: TextStyle(fontSize: 12.5)),
            ],
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.of(context).pop((
              name: _name.text,
              period: _period.text,
              weight: int.tryParse(_weight.text.trim()) ?? 0,
              desc: _desc.text,
            )),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}