import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'office_overview.dart';
import 'profile_screen.dart';
import 'projects_repository.dart';

/// قائمة مشاريعي. المكتب الهندسي ينشئ المشاريع، والمالك والمقاول يرونها بعد إضافتهما.
class ProjectsScreen extends StatelessWidget {
  final AppProfile profile;
  const ProjectsScreen({super.key, required this.profile});

  void _open(BuildContext context, ProjectSummary p) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProjectShell(projectId: p.id)));
  }

  Future<void> _create(BuildContext context) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _NewProjectDialog(profile: profile),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('مشاريعي'),
        actions: [
          IconButton(
            tooltip: 'حسابي',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => ProfileScreen(profile: profile))),
          ),
        ],
      ),
      floatingActionButton: profile.role == AmRole.office
          ? FloatingActionButton.extended(
              onPressed: () => _create(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('مشروع جديد'),
            )
          : null,
      body: StreamBuilder<List<ProjectSummary>>(
        stream: ProjectsRepository.mine(profile.uid),
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('تعذّر تحميل المشاريع. راجع قواعد Firestore واتصالك.')));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  profile.role == AmRole.office
                      ? 'لا توجد مشاريع. أنشئ مشروعاً بالضغط على «مشروع جديد» بعد أن يسجّل المالك والمقاول حسابيهما.'
                      : 'لا توجد مشاريع بعد. يضيفك المكتب الهندسي إلى المشروع ببريدك الإلكتروني.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final p = list[i];
              return Card(
                child: ListTile(
                  title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${p.location.isEmpty ? '' : '${p.location} • '}دورك: ${p.role.label} • ${p.statusLabel}'),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => _open(context, p),
                ),
              );
            },
          );
        },
      ),
    );
  }
}


/// نافذة إنشاء مشروع. حقول الكتابة تُدار داخل الـ State كي تُتلف بعد إغلاق النافذة تماماً.
class _NewProjectDialog extends StatefulWidget {
  final AppProfile profile;
  const _NewProjectDialog({required this.profile});

  @override
  State<_NewProjectDialog> createState() => _NewProjectDialogState();
}

class _NewProjectDialogState extends State<_NewProjectDialog> {
  final _name = TextEditingController();
  final _loc = TextEditingController();
  final _owner = TextEditingController();
  final _contractor = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _loc.dispose();
    _owner.dispose();
    _contractor.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await ProjectsRepository.create(
      office: widget.profile,
      name: _name.text,
      location: _loc.text,
      ownerEmail: _owner.text,
      contractorEmail: _contractor.text,
    );
    if (!mounted) return;
    if (err == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('مشروع جديد'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'اسم المشروع')),
          TextField(controller: _loc, decoration: const InputDecoration(labelText: 'الموقع')),
          TextField(
            controller: _owner,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'بريد المالك (مسجّل مسبقاً)'),
          ),
          TextField(
            controller: _contractor,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'بريد المقاول (مسجّل مسبقاً)'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('إلغاء')),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('إنشاء'),
        ),
      ],
    );
  }
}