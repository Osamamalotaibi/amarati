import 'package:flutter/material.dart';
import 'package:amarati/features/auth/presentation/screens/login_screen.dart';

/// واجهة المشروع المشتركة بين المكتب الهندسي والمالك.
/// - [OfficeOverview] للمكتب الهندسي، و[ProjectShell] مع `role: AmRole.owner` للمالك.
/// - الحالة (الاعتمادات، التحديثات، الملاحظات...) مخزّنة في كائن واحد مشترك،
///   فأي قرار يسجّله المكتب يظهر عند المالك والعكس، ما دام التطبيق شغّالاً.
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
  String get who => switch (this) {
        AmRole.office => 'مكتب الرؤية الهندسي',
        AmRole.owner => 'أسامة العتيبي',
        AmRole.contractor => 'مؤسسة البناء المتقدم',
      };
  String get opsTab => switch (this) {
        AmRole.office => 'العمليات',
        AmRole.owner => 'اعتماد المرحلة',
        AmRole.contractor => 'تنفيذ المرحلة',
      };
}

String _ar(Object v) => v
    .toString()
    .replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

class _Stage {
  final String name;
  final String period;
  final int weight;
  final String desc;
  const _Stage(this.name, this.period, this.weight, this.desc);
}

const _stages = <_Stage>[
  _Stage('أعمال الحفر والموقع', '1–12 سبتمبر 2026', 10, 'تسوية الموقع والحفر حتى منسوب التأسيس.'),
  _Stage('الأساسات والقواعد', '13–27 سبتمبر 2026', 13, 'صب القواعد المنفصلة والميدة وفق المخطط الإنشائي.'),
  _Stage('أعمدة الدور الأرضي', '28 سبتمبر – 17 أكتوبر 2026', 18, 'تسليح وصب أعمدة الدور الأرضي.'),
  _Stage('سقف الدور الأرضي', '18–25 أكتوبر 2026', 15, 'أعمال الشدة والتسليح والصب، وفق المخطط الإنشائي المعتمد.'),
  _Stage('أعمدة الدور الأول', '26 أكتوبر – 8 نوفمبر 2026', 14, 'تسليح وصب أعمدة الدور الأول.'),
  _Stage('سقف الدور الأول', '9–23 نوفمبر 2026', 12, 'شدة وتسليح وصب سقف الدور الأول.'),
  _Stage('البناء والعزل', '24 نوفمبر – 28 ديسمبر 2026', 10, 'أعمال البلوك والعزل المائي والحراري.'),
  _Stage('التشطيبات النهائية', '29 ديسمبر 2026 – 15 فبراير 2027', 8, 'اللياسة والدهانات والأرضيات والتركيبات.'),
];

// ================================================================ النماذج والحالة المشتركة

enum _Tech { pending, approved, rejected }

enum _Owner { notSent, pending, approved, rejected }

enum _UStatus { review, accepted, returned }

enum _IStatus { open, review, closed }

class _Entry {
  final String by;
  final String what;
  final String note;
  final String time;
  const _Entry(this.by, this.what, this.note, this.time);
}

class _Upd {
  final int id;
  final String title;
  final int pct;
  final String notes;
  final String time;
  final int photos;
  _UStatus status;
  String decision = '';
  String decisionBy = '';
  _Upd(this.id, this.title, this.pct, this.notes, this.time, this.photos, this.status);
}

class _Iss {
  final int id;
  final String text;
  final String from;
  final String time;
  _IStatus status;
  final List<_Entry> log;
  _Iss(this.id, this.text, this.from, this.time, this.status, [List<_Entry>? log]) : log = log ?? [];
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
  final String text;
  final String time;
  final Set<AmRole> to;
  final Set<AmRole> seen = {};
  _Notif(this.text, this.time, this.to);
}

class _Task {
  final String text;
  final int tab;
  const _Task(this.text, this.tab);
}

/// حالة العرض التجريبي، مشتركة بين كل الشاشات. عند ربط Firebase تُستبدل بقراءة وكتابة Firestore.
class _DemoStore extends ChangeNotifier {
  _DemoStore() {
    _seed();
  }

  int cur = 2;
  int pct = 85;
  _Tech tech = _Tech.pending;
  _Owner owner = _Owner.notSent;
  String? desc;
  int _nid = 10;
  List<_Entry> log = [];
  List<_Upd> updates = [];
  List<_Iss> issues = [];
  List<_DocI> docs = [];
  List<_Notif> notifs = [];

  void _seed() {
    cur = 2;
    pct = 85;
    tech = _Tech.pending;
    owner = _Owner.notSent;
    desc = null;
    _nid = 10;
    log = [];
    updates = [
      _Upd(1, 'أعمدة الدور الأرضي', 85,
          'ظهر ميلان بسيط في أحد الأعمدة ويحتاج إلى تعديل قبل متابعة الصب. تم تثبيت الشدة وتصحيح الشاقول للأعمدة الباقية.',
          '١٥ أكتوبر ٢٠٢٦، ٨:٤٥ ص • المقاول', 2, _UStatus.review),
    ];
    issues = [
      _Iss(1, 'لوحظ ميلان بسيط في أحد الأعمدة ويحتاج إلى تعديل قبل متابعة الصب.', 'المكتب الهندسي',
          '١٦ أكتوبر ٢٠٢٦، ٩:٢٠ ص', _IStatus.open),
    ];
    docs = [
      const _DocI('مخطط التسليح – سقف الدور الأرضي.pdf', 'مخطط', '2.4 MB', 'المكتب الهندسي', '١٥ أكتوبر ٢٠٢٦'),
      const _DocI('قائمة الفحص قبل الصب.pdf', 'فحص', '310 KB', 'المكتب الهندسي', '١٥ أكتوبر ٢٠٢٦'),
      const _DocI('فاتورة حديد التسليح.pdf', 'فاتورة', '640 KB', 'المقاول', '١٢ أكتوبر ٢٠٢٦'),
      const _DocI('رخصة البناء.pdf', 'ترخيص', '1.1 MB', 'المالك', '٢ سبتمبر ٢٠٢٦'),
    ];
    notifs = [
      _Notif('وصل طلب الاعتماد الفني لمرحلة سقف الدور الأرضي', '١٥ أكتوبر ٢٠٢٦، ٩:٢٠ ص', {AmRole.office}),
      _Notif('أرسل المقاول تحديثاً جديداً: أعمدة الدور الأرضي', '١٥ أكتوبر ٢٠٢٦، ٨:٤٥ ص', {AmRole.owner, AmRole.office}),
      _Notif('أضاف المكتب الهندسي ملاحظة على أعمدة الدور الأرضي', '١٦ أكتوبر ٢٠٢٦، ٩:٢٠ ص', {AmRole.owner, AmRole.contractor}),
    ];
  }

  void reset() {
    _seed();
    notifyListeners();
  }

  // ---------- مشتقات ----------
  _Stage? get next => cur + 1 < _stages.length ? _stages[cur + 1] : null;
  bool get both => tech == _Tech.approved && owner == _Owner.approved;
  int get approvedCount => (tech == _Tech.approved ? 1 : 0) + (owner == _Owner.approved ? 1 : 0);

  int get overall {
    double t = 0;
    for (var i = 0; i < cur; i++) {
      t += _stages[i].weight;
    }
    t += _stages[cur].weight * pct / 100;
    return t.round();
  }

  int issueBadge(AmRole r) => issues
      .where((i) => i.status == _IStatus.open || (i.status == _IStatus.review && r == AmRole.office))
      .length;

  int unseen(AmRole r) => notifs.where((n) => n.to.contains(r) && !n.seen.contains(r)).length;

  List<_Notif> notifsFor(AmRole r) => notifs.where((n) => n.to.contains(r)).toList();

  void markSeen(AmRole r) {
    for (final n in notifs) {
      if (n.to.contains(r)) n.seen.add(r);
    }
    notifyListeners();
  }

  List<_Task> tasks(AmRole r) {
    final t = <_Task>[];
    final n = next;
    final reviewing = updates.where((x) => x.status == _UStatus.review).length;
    if (r == AmRole.owner) {
      if (n != null && owner == _Owner.pending) t.add(_Task('طلب اعتماد مرحلة ${n.name} بانتظار قرارك', 1));
      if (reviewing > 0) t.add(_Task('${_ar(reviewing)} تحديث بانتظار مراجعتك', 2));
    } else if (r == AmRole.contractor) {
      final open = issues.where((x) => x.status == _IStatus.open).length;
      final returned = updates.where((x) => x.status == _UStatus.returned).length;
      if (n != null && both) t.add(_Task('اكتمل الاعتمادان. ابدأ مرحلة ${n.name}', 1));
      if (open > 0) t.add(_Task('${_ar(open)} ملاحظة بانتظار معالجتك', 3));
      if (returned > 0) t.add(_Task('${_ar(returned)} تحديث أُعيد للتعديل', 2));
      if (pct < 100) t.add(const _Task('أرسل تحديث اليوم بنسبة الإنجاز', 2));
    } else {
      if (n != null && tech == _Tech.pending) t.add(_Task('راجع الاعتماد الفني لمرحلة ${n.name}', 1));
      if (n != null && (tech == _Tech.rejected || owner == _Owner.rejected)) {
        t.add(const _Task('المرحلة مرفوضة. عدّل التعريف وأعد الإرسال', 1));
      }
      if (reviewing > 0) t.add(_Task('${_ar(reviewing)} تحديث بانتظار مراجعتك', 2));
      final rv = issues.where((x) => x.status == _IStatus.review).length;
      if (rv > 0) t.add(_Task('${_ar(rv)} معالجة بانتظار إغلاقك', 3));
    }
    return t;
  }

  // ---------- مساعدات ----------
  void _notify(String text, Iterable<AmRole> to) {
    notifs.insert(0, _Notif(text, 'الآن', to.toSet()));
  }

  void _logAppr(AmRole by, String what, String note) {
    log.add(_Entry(by.label, what, note.trim(), 'الآن'));
  }

  // ---------- الإجراءات (ترجع نص الخطأ أو null عند النجاح) ----------
  String? saveDesc(AmRole by, String text) {
    if (by != AmRole.office) return 'تعديل تعريف المرحلة من صلاحية المكتب الهندسي.';
    final n = next;
    if (n == null) return 'لا توجد مرحلة قادمة.';
    if (text.trim().isEmpty) return 'اكتب وصف المرحلة';
    desc = text.trim();
    tech = _Tech.pending;
    owner = _Owner.notSent;
    _logAppr(by, 'عدّل تعريف المرحلة وأعاد المراجعة', '');
    _notify('عدّل المكتب الهندسي تعريف مرحلة ${n.name}', [AmRole.owner]);
    notifyListeners();
    return null;
  }

  String? techDecide(AmRole by, bool approve, String note) {
    if (by != AmRole.office) return 'الاعتماد الفني من صلاحية المكتب الهندسي فقط.';
    final n = next;
    if (n == null) return 'لا توجد مرحلة قادمة.';
    if (tech != _Tech.pending) return 'تم اتخاذ القرار الفني مسبقاً.';
    if (!approve && note.trim().isEmpty) return 'اكتب سبب الرفض';
    tech = approve ? _Tech.approved : _Tech.rejected;
    // بعد الاعتماد الفني يصل الطلب للمالك مباشرة دون خطوة إرسال منفصلة.
    if (approve) owner = _Owner.pending;
    _logAppr(by, approve ? 'اعتمد المرحلة فنياً' : 'رفض المرحلة فنياً', note);
    _notify(approve ? 'اعتمد المكتب الهندسي فنياً مرحلة ${n.name}. بانتظار موافقتك' : 'رفض المكتب الهندسي مرحلة ${n.name} فنياً',
        [AmRole.owner]);
    notifyListeners();
    return null;
  }

  String? ownerDecide(AmRole by, bool approve, String note) {
    if (by != AmRole.owner) return 'قرار المالك لا يُسجَّل إلا من حساب المالك.';
    final n = next;
    if (n == null) return 'لا توجد مرحلة قادمة.';
    if (owner != _Owner.pending) return 'لا يوجد طلب بانتظار قرارك.';
    if (!approve && note.trim().isEmpty) return 'اكتب سبب الرفض';
    owner = approve ? _Owner.approved : _Owner.rejected;
    _logAppr(by, approve ? 'وافق على المرحلة' : 'رفض المرحلة', note);
    _notify(approve ? 'وافق المالك على مرحلة ${n.name}' : 'رفض المالك مرحلة ${n.name}', [AmRole.office]);
    if (both) _notify('اكتمل الاعتمادان. يمكنك بدء مرحلة ${n.name}', [AmRole.contractor]);
    notifyListeners();
    return null;
  }

  String? reviewUpdate(AmRole by, _Upd u, bool accept, String note) {
    if (u.status != _UStatus.review) return 'تمت مراجعة هذا التحديث مسبقاً.';
    if (!accept && note.trim().isEmpty) return 'اكتب ما يحتاج إلى تعديل';
    u.status = accept ? _UStatus.accepted : _UStatus.returned;
    u.decision = note.trim();
    u.decisionBy = by.label;
    if (!accept) {
      issues.insert(0, _Iss(_nid++, note.trim(), by.label, 'الآن', _IStatus.open));
    }
    _notify(accept ? 'قبل ${by.label} تحديث ${u.title}' : 'أعاد ${by.label} تحديث ${u.title} للتعديل',
        AmRole.values.where((r) => r != by));
    notifyListeners();
    return null;
  }

  String? addIssue(AmRole by, String text) {
    if (text.trim().isEmpty) return 'اكتب الملاحظة';
    issues.insert(0, _Iss(_nid++, text.trim(), by.label, 'الآن', _IStatus.open));
    _notify('أضاف ${by.label} ملاحظة جديدة', AmRole.values.where((r) => r != by));
    notifyListeners();
    return null;
  }

  String? closeIssue(AmRole by, _Iss i, bool close, String note) {
    if (by != AmRole.office) return 'إغلاق الملاحظة من صلاحية المكتب الهندسي.';
    if (i.status != _IStatus.review) return 'الملاحظة ليست قيد المراجعة.';
    if (!close && note.trim().isEmpty) return 'اكتب سبب الإعادة';
    i.log.add(_Entry(by.label, close ? 'أغلق الملاحظة' : 'أعاد فتح الملاحظة', note.trim(), 'الآن'));
    i.status = close ? _IStatus.closed : _IStatus.open;
    _notify(close ? 'أُغلقت الملاحظة ${_ar(i.id)}' : 'أُعيد فتح الملاحظة ${_ar(i.id)}', [AmRole.owner, AmRole.contractor]);
    notifyListeners();
    return null;
  }

  // ---------- إجراءات المقاول ----------
  String? submitUpdate(AmRole by, String title, int newPct, String notes, int photos) {
    if (by != AmRole.contractor) return 'إرسال التحديث من صلاحية المقاول.';
    if (notes.trim().isEmpty) return 'اكتب ملاحظات التحديث';
    if (newPct < pct) return 'نسبة الإنجاز لا تقل عن النسبة الحالية (${_ar(pct)}%).';
    updates.insert(0, _Upd(_nid++, title, newPct, notes.trim(), 'الآن • المقاول', photos, _UStatus.review));
    pct = newPct;
    _notify('أرسل المقاول تحديثاً جديداً: $title', [AmRole.office, AmRole.owner]);
    notifyListeners();
    return null;
  }

  String? resolveIssue(AmRole by, _Iss i, String note) {
    if (by != AmRole.contractor) return 'معالجة الملاحظة من صلاحية المقاول.';
    if (i.status != _IStatus.open) return 'الملاحظة ليست مفتوحة.';
    if (note.trim().isEmpty) return 'اكتب ما تمت معالجته';
    i.log.add(_Entry(by.label, 'عالج الملاحظة', note.trim(), 'الآن'));
    i.status = _IStatus.review;
    _notify('عالج المقاول الملاحظة ${_ar(i.id)} وتنتظر إغلاقك', [AmRole.office]);
    notifyListeners();
    return null;
  }

  String? startNext(AmRole by) {
    if (by != AmRole.contractor) return 'بدء المرحلة من صلاحية المقاول.';
    final n = next;
    if (n == null) return 'لا توجد مرحلة قادمة.';
    if (!both) return 'لا تبدأ المرحلة قبل اعتماد المكتب الهندسي والمالك معاً.';
    if (pct < 100) return 'أنهِ أعمال المرحلة الحالية (١٠٠٪) أولاً بتحديث يومي.';
    cur++;
    pct = 0;
    tech = _Tech.pending;
    owner = _Owner.notSent;
    desc = null;
    log.add(_Entry(by.label, 'بدأ مرحلة ${n.name}', '', 'الآن'));
    _notify('بدأ المقاول مرحلة ${n.name}', [AmRole.office, AmRole.owner]);
    notifyListeners();
    return null;
  }
}

final _store = _DemoStore();

// ================================================================ الواجهات العامة

/// واجهة المكتب الهندسي.
class OfficeOverview extends StatelessWidget {
  final int initialTab;

  /// يُستدعى عند الضغط على سهم الرجوع أو على اسم الحساب (مثلاً للعودة لتسجيل الدخول).
  final VoidCallback? onBack;

  const OfficeOverview({super.key, this.initialTab = 0, this.onBack});

  @override
  Widget build(BuildContext context) =>
      ProjectShell(role: AmRole.office, initialTab: initialTab, onBack: onBack);
}

/// الواجهة المشتركة. التبويب: 0 نظرة عامة، 1 العمليات/اعتماد المرحلة،
/// 2 التحديث اليومي، 3 الملاحظات، 4 المستندات.
class ProjectShell extends StatefulWidget {
  final AmRole role;
  final int initialTab;
  final VoidCallback? onBack;

  const ProjectShell({super.key, required this.role, this.initialTab = 0, this.onBack});

  @override
  State<ProjectShell> createState() => _ProjectShellState();
}

class _ProjectShellState extends State<ProjectShell> {
  late int _tab = widget.initialTab;
  _IStatus? _filter;
  final _scroll = ScrollController();
  final _newNote = TextEditingController();
  final _updNotes = TextEditingController();
  double _updPct = 0;
  int _updPhotos = 0;

  AmRole get _role => widget.role;

  @override
  void initState() {
    super.initState();
    _store.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _store.removeListener(_changed);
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

  void _openNotifs(_Pal p) {
    _store.markSeen(_role);
    final list = _store.notifsFor(_role);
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

  Future<void> _editDesc() async {
    final n = _store.next;
    if (n == null) return;
    final c = TextEditingController(text: _store.desc ?? n.desc);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تعديل تعريف المرحلة'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(controller: c, minLines: 3, maxLines: 6),
            const SizedBox(height: 8),
            const Text('الحفظ يعيد الاعتمادين إلى بداية المراجعة.', style: TextStyle(fontSize: 12.5)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('حفظ التعريف')),
          ],
        ),
      ),
    );
    c.dispose();
    if (v == null) return;
    _res(_store.saveDesc(_role, v), 'حُفظ التعريف وأُعيدت المراجعة');
  }

  void _addIssue() {
    final err = _store.addIssue(_role, _newNote.text);
    if (err == null) _newNote.clear();
    _res(err, 'أُضيفت الملاحظة');
  }

  // ---------- البناء ----------
  @override
  Widget build(BuildContext context) {
    final p = _Pal(Theme.of(context).brightness == Brightness.dark);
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
                      unread: _store.unseen(_role),
                      onBack: widget.onBack,
                      onBell: () => _openNotifs(p),
                    ),
                    const SizedBox(height: 14),
                    _Crumb(p: p),
                    const SizedBox(height: 14),
                    _Hero(percent: _store.overall),
                    const SizedBox(height: 14),
                    _Tabs(p: p, role: _role, selected: _tab, issues: _store.issueBadge(_role), onTab: _go),
                    const SizedBox(height: 14),
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(height: 14),
                      items[i],
                    ],
                    const SizedBox(height: 18),
                    Center(
                      child: Text('بيانات المشروع تجريبية للعرض فقط.', style: TextStyle(fontSize: 12.5, color: p.muted)),
                    ),
                    Center(
                      child: TextButton(
                        onPressed: () {
                          _store.reset();
                          _toast('أُعيدت بيانات العرض');
                        },
                        style: TextButton.styleFrom(foregroundColor: p.brand),
                        child: const Text('إعادة ضبط بيانات العرض'),
                      ),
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
    final t = _store.tasks(_role);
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
        _NextStage(p: p, stage: next, desc: _store.desc ?? next.desc, number: _store.cur + 2, approved: _store.both),
        _approvalsCard(p, next),
      ],
      _Card(p: p, children: [
        _CardHead(p: p, title: 'مراحل المشروع', trailing: _Pill('قيد التنفيذ', p.info)),
        for (var i = 0; i < _stages.length; i++)
          _StageRow(
            p: p,
            index: i,
            stage: _stages[i],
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
      _Tech.pending => _Pill('بانتظار مراجعة المكتب', p.sand),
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
        trailing: Text('${_store.approvedCount} / 2', style: TextStyle(fontSize: 13, color: p.muted)),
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

  // ================================================================ العمليات / اعتماد المرحلة

  Widget _logCard(_Pal p) => _Card(p: p, children: [
        _CardHead(p: p, title: 'سجل القرارات'),
        for (final e in _store.log.reversed) _LogItem(p: p, e: e),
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
        ])
      ];
    }
    final stageCard = _NextStage(
      p: p,
      stage: next,
      desc: _store.desc ?? next.desc,
      number: _store.cur + 2,
      approved: _store.both,
      onEdit: (_role == AmRole.office && !_store.both) ? _editDesc : null,
    );

    if (_role == AmRole.contractor) return _contractorOps(p, next, stageCard);

    if (_role == AmRole.owner) {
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
            Text('يصلك الطلب بعد أن يراجع المكتب الهندسي المرحلة ويعتمدها فنياً.',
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
              onApprove: (n) => _res(_store.ownerDecide(_role, true, n), 'تمت الموافقة'),
              onReject: (n) => _res(_store.ownerDecide(_role, false, n), 'سُجّل الرفض'),
            ),
        ]),
        _approvalsCard(p, next),
        if (_store.log.isNotEmpty) _logCard(p),
      ];
    }

    // المكتب الهندسي
    final techPill = switch (_store.tech) {
      _Tech.pending => _Pill('بانتظار المراجعة', p.sand),
      _Tech.approved => _Pill('معتمد فنياً', p.ok),
      _Tech.rejected => _Pill('مرفوض', p.bad),
    };
    final ownerMsg = switch (_store.owner) {
      _Owner.notSent => '',
      _Owner.pending => 'اعتُمدت فنياً. بقي اعتماد المالك.',
      _Owner.approved => 'وافق المالك على المرحلة.',
      _Owner.rejected => 'رفض المالك المرحلة. عدّل التعريف ثم أعد المراجعة.',
    };
    return [
      stageCard,
      _Card(p: p, children: [
        _CardHead(p: p, icon: Icons.description_outlined, title: 'مراجعة الاعتماد الفني', trailing: techPill),
        Text('راجع ملفات نطاق المرحلة ثم اعتمدها أو ارفضها مع السبب.', style: TextStyle(fontSize: 13, color: p.muted)),
        ..._scopeFiles(p),
        if (_store.tech == _Tech.pending)
          _DecisionBox(
            p: p,
            label: 'ملاحظة القرار',
            hint: 'مطلوبة عند الرفض',
            approve: 'اعتماد فني',
            reject: 'رفض مع ملاحظة',
            onApprove: (n) => _res(_store.techDecide(_role, true, n), 'تم الاعتماد الفني'),
            onReject: (n) => _res(_store.techDecide(_role, false, n), 'سُجّل الرفض'),
          ),
      ]),
      if (_store.tech == _Tech.approved)
        _Note(tint: _store.owner == _Owner.approved ? p.ok : p.sand,
            icon: _store.owner == _Owner.approved ? Icons.check_rounded : Icons.schedule_rounded,
            text: ownerMsg),
      _approvalsCard(p, next),
      if (_store.log.isNotEmpty) _logCard(p),
    ];
  }

  List<Widget> _contractorOps(_Pal p, _Stage next, Widget stageCard) {
    final curStage = _stages[_store.cur];
    final ready = _store.both;
    final msg = ready
        ? (_store.pct >= 100
            ? 'اكتمل الاعتمادان وأنهيت أعمال المرحلة الحالية. يمكنك البدء.'
            : 'اكتمل الاعتمادان، لكن أنهِ أعمال المرحلة الحالية (١٠٠٪) أولاً بتحديث يومي.')
        : 'لا تبدأ المرحلة قبل اعتماد المكتب الهندسي والمالك معاً.';
    return [
      _Card(p: p, children: [
        _CardHead(p: p, icon: Icons.construction_rounded, title: 'المرحلة الحالية', trailing: _Pill('قيد التنفيذ', p.info)),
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
        _CardHead(p: p, icon: Icons.play_arrow_rounded, title: 'بدء المرحلة القادمة'),
        _Note(tint: ready && _store.pct >= 100 ? p.ok : p.sand, icon: ready ? Icons.check_rounded : Icons.lock_outline_rounded, text: msg),
        FilledButton(
          style: _filledStyle(p),
          onPressed: ready ? () => _res(_store.startNext(_role), 'بدأت مرحلة ${next.name}') : null,
          child: Text('بدء ${next.name}'),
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
          Text(_stages[_store.cur].name, style: TextStyle(fontSize: 13, color: p.muted)),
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
            onPressed: () {
              final err = _store.submitUpdate(
                  _role, _stages[_store.cur].name, sliderVal.round(), _updNotes.text, _updPhotos);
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
          onApprove: (n) => _res(_store.reviewUpdate(_role, u, true, n), 'قُبل التحديث'),
          onReject: (n) => _res(_store.reviewUpdate(_role, u, false, n), 'أُعيد التحديث وأُضيفت ملاحظة'),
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
      _CardHead(p: p, title: 'ملاحظة ${_ar(i.id)}', trailing: pill),
      Text('${i.from} • ${i.time}', style: TextStyle(fontSize: 12.5, color: p.muted)),
      _Quote(p: p, text: i.text),
      for (final e in i.log) _LogItem(p: p, e: e),
      if (i.status == _IStatus.open && _role == AmRole.contractor)
        _ResolveBox(
          p: p,
          onSubmit: (n) => _res(_store.resolveIssue(_role, i, n), 'أُرسلت المعالجة لمراجعة المكتب'),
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
          onApprove: (n) => _res(_store.closeIssue(_role, i, true, n), 'أُغلقت الملاحظة'),
          onReject: (n) => _res(_store.closeIssue(_role, i, false, n), 'أُعيد فتح الملاحظة'),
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
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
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
            Text(role.label,
                style: TextStyle(fontFamily: _disp, fontSize: 16, fontWeight: FontWeight.w700, height: 1.5, color: p.ink)),
            Text('${role.who} • تبديل الحساب', style: TextStyle(fontSize: 13, color: p.muted, height: 1.4)),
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
  const _Crumb({required this.p});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('مشاريعي / مشروع فيلا البيان', style: TextStyle(fontSize: 12.5, color: p.muted)),
        Text('فيلا البيان',
            style: TextStyle(fontFamily: _disp, fontSize: 26, fontWeight: FontWeight.w700, height: 1.4, color: p.ink)),
        Text('الرياض، حي البيان • رقم المشروع ${_ar(1)}', style: TextStyle(fontSize: 13, color: p.muted)),
      ]);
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
  final String desc;
  final int number;
  final bool approved;
  final VoidCallback? onEdit;
  const _NextStage({
    required this.p,
    required this.stage,
    required this.desc,
    required this.number,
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
            child: Text('المرحلة ${_ar('$number / ${_stages.length}')}', style: TextStyle(color: soft, fontSize: 13)),
          ),
          _Pill(approved ? 'معتمدة' : 'بانتظار الاعتماد',
              approved ? const _Tint(Color(0xFFDCEEDF), Color(0xFF1C6A3E)) : const _Tint(_gold, Color(0xFF2B2208))),
        ]),
        const SizedBox(height: 10),
        Text(stage.name,
            style: const TextStyle(fontFamily: _disp, color: ink, fontSize: 19, fontWeight: FontWeight.w700, height: 1.4)),
        const SizedBox(height: 10),
        Text(desc, style: TextStyle(color: soft, fontSize: 13)),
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