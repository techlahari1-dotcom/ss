import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../theme/tokens.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';

class StudentsPage extends StatefulWidget {
  const StudentsPage({super.key});
  @override
  State<StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends State<StudentsPage> {
  String _cls = '';
  String _q = '';
  Timer? _deb;
  late Future<Json> _f = _fetch();

  Future<Json> _fetch() async {
    final api = context.api;
    final r = await Future.wait([
      api.get('/classes'),
      api.get('/students', query: {if (_cls.isNotEmpty) 'class': _cls, if (_q.isNotEmpty) 'q': _q}),
    ]);
    return {'classes': r[0].list('classes'), 'students': r[1].list('students')};
  }

  void _refresh() => setState(() => _f = _fetch());

  @override
  void dispose() { _deb?.cancel(); super.dispose(); }

  Future<void> _add() async {
    final created = await showDialog<Json>(context: context, builder: (_) => const _AddStudentDialog());
    if (created == null || !mounted) return;
    _refresh();
    final login = created['login'] as Json;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Parent login created'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Share this with the parent now. The password is shown only once.', style: TextStyle(color: ctx.c.text2)),
          const SizedBox(height: Space.lg),
          SelectableText('Admission number: ${login['userId']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          SelectableText('Temporary password: ${login['tempPassword']}', style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PageBody(
      child: FutureBuilder<Json>(
        future: _f,
        builder: (context, snap) {
          final classes = snap.hasData ? snap.data!.list('classes').map((x) => x['name'] as String).toList() : <String>[];
          final students = snap.hasData ? snap.data!.list('students') : <Json>[];
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: Space.md, runSpacing: Space.md, crossAxisAlignment: WrapCrossAlignment.center, children: [
              ClassDropdown(classes: classes, value: _cls, allLabel: 'All classes', onChanged: (v) { _cls = v; _refresh(); }),
              SizedBox(width: 280, child: TextField(
                decoration: const InputDecoration(hintText: 'Search name or admission no.', prefixIcon: Icon(Icons.search_rounded), contentPadding: EdgeInsets.symmetric(vertical: 10)),
                onChanged: (v) { _deb?.cancel(); _deb = Timer(const Duration(milliseconds: 350), () { _q = v.trim(); _refresh(); }); },
              )),
              AppButton(label: 'Add student', icon: Icons.add_rounded, onPressed: _add),
            ]),
            const SizedBox(height: Space.lg),
            if (snap.hasError) ErrorState(message: errText(snap.error!), onRetry: _refresh)
            else if (!snap.hasData) const SkeletonList()
            else if (students.isEmpty) const EmptyState(icon: Icons.search_off_rounded, title: 'No students found', message: 'Try another class or name.')
            else AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (var i = 0; i < students.length && i < 150; i++) FadeSlideIn(
                  delayMs: i < 12 ? i * 30 : 0, dy: 8,
                  child: InkWell(
                    onTap: () => showDialog<void>(context: context, builder: (_) => _StudentDialog(id: students[i]['id'] as String)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.md),
                      decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: c.border))),
                      child: Row(children: [
                        AppAvatar(initials(students[i]['name'] as String)),
                        const SizedBox(width: Space.md),
                        Expanded(flex: 3, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(students[i]['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(students[i]['admNo'] as String, style: TextStyle(color: c.text3, fontSize: 12)),
                        ])),
                        StatusBadge('${students[i]['class']}', tone: Tone.info),
                        if (isWide(context)) Expanded(flex: 2, child: Padding(padding: const EdgeInsets.only(left: Space.xl), child: Text(students[i]['parentName'] as String, style: TextStyle(color: c.text2)))),
                        Icon(Icons.chevron_right_rounded, color: c.text3),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
            if (students.length > 150) Padding(padding: const EdgeInsets.only(top: Space.md), child: Text('Showing the first 150. Use class or search to narrow down.', style: TextStyle(color: c.text3))),
          ]);
        },
      ),
    );
  }
}

class _StudentDialog extends StatelessWidget {
  const _StudentDialog({required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 520),
        child: Loader<Json>(
          load: () => context.api.get('/students/$id'),
          builder: (ctx, d, _) {
            final s = d.obj('student'); final a = d.obj('attendance'); final f = d.obj('fees');
            return Padding(
              padding: const EdgeInsets.all(Space.xxl),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  AppAvatar(initials(s['name'] as String), size: 56),
                  const SizedBox(width: Space.lg),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s['name'] as String, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    Text('Class ${s['class']} - Roll ${s['roll']} - ${s['admNo']}', style: TextStyle(color: c.text2)),
                  ])),
                ]),
                const SizedBox(height: Space.xl),
                Row(children: [
                  ProgressRing(fraction: ((a['percent'] ?? 0) as num) / 100, color: c.ok, track: c.sunken, label: '${a['percent']}%', size: 76),
                  const SizedBox(width: Space.xl),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Attendance', style: TextStyle(fontWeight: FontWeight.w700)),
                    Text('${a['present']} of ${a['total']} days present', style: TextStyle(color: c.text2)),
                  ])),
                ]),
                const SizedBox(height: Space.xl),
                Row(children: [
                  Expanded(child: _Mini('Paid', inr((f['paid'] ?? 0) as num), c.okTint, c.okText)),
                  const SizedBox(width: Space.md),
                  Expanded(child: _Mini('Due', inr((f['due'] ?? 0) as num), c.badTint, c.badText)),
                ]),
                const SizedBox(height: Space.xl),
                Text('Parent: ${s['parentName']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                SelectableText('Phone: ${s['parentPhone']}', style: TextStyle(color: c.text2)),
                const SizedBox(height: Space.lg),
                Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))),
              ]),
            );
          },
        ),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini(this.label, this.value, this.bg, this.fg);
  final String label, value;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(Space.md),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(Radii.md)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
          Text(value, style: TextStyle(color: fg, fontSize: 18, fontWeight: FontWeight.w800)),
        ]),
      );
}

class _AddStudentDialog extends StatefulWidget {
  const _AddStudentDialog();
  @override
  State<_AddStudentDialog> createState() => _AddStudentDialogState();
}

class _AddStudentDialogState extends State<_AddStudentDialog> {
  final _name = TextEditingController(), _parent = TextEditingController(), _phone = TextEditingController();
  List<String> _classes = [];
  String _cls = '';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    context.api.get('/classes').then((r) {
      if (!mounted) return;
      setState(() { _classes = r.list('classes').map((x) => x['name'] as String).toList(); if (_classes.isNotEmpty) _cls = _classes.first; });
    }).catchError((e) { if (mounted) setState(() => _error = errText(e as Object)); });
  }

  @override
  void dispose() { _name.dispose(); _parent.dispose(); _phone.dispose(); super.dispose(); }

  Future<void> _save() async {
    setState(() { _busy = true; _error = null; });
    try {
      final r = await context.api.post('/students', {'name': _name.text, 'class': _cls, 'parentName': _parent.text, 'parentPhone': _phone.text});
      if (mounted) Navigator.pop(context, r);
    } catch (e) {
      if (mounted) setState(() { _error = errText(e); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add student'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            LabeledField('Student name', _name),
            const FieldLabel('Class'),
            ClassDropdown(classes: _classes, value: _cls, onChanged: (v) => setState(() => _cls = v)),
            LabeledField('Parent name', _parent),
            LabeledField('Parent phone (10 digits)', _phone, keyboard: TextInputType.phone, maxLength: 10),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: Space.md), child: Text(_error!, style: TextStyle(color: context.c.badText, fontWeight: FontWeight.w600))),
          ])),
        ),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
          AppButton(label: 'Add student', loading: _busy, onPressed: _classes.isEmpty ? null : _save),
        ],
      );
}
