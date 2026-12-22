import 'package:flutter/material.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../theme/tokens.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';

Future<String?> _pickDate(BuildContext context, {bool pastOnly = false, String? initial}) async {
  final now = DateTime.now();
  final d = await showDatePicker(
    context: context, initialDate: initial == null ? now : DateTime.parse(initial),
    firstDate: DateTime(now.year - 1), lastDate: pastOnly ? now : DateTime(now.year + 1),
  );
  return d == null ? null : isoDate(d);
}

// ======================= HOME =======================
class TeacherHome extends StatelessWidget {
  const TeacherHome({super.key});
  @override
  Widget build(BuildContext context) {
    final api = context.api; final me = context.session.userId; final c = context.c;
    return Loader<List<Json>>(
      load: () => Future.wait([api.get('/timetable', query: {'teacherId': me}), api.get('/notices'), api.get('/leaves')]),
      builder: (context, d, reload) {
        final today = todayWeekday();
        final periods = d[0].list('periods').where((p) => p['day'] == today).toList();
        final notices = d[1].list('notices').take(3).toList();
        final leaves = d[2].list('leaves').take(3).toList();
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(padding: const EdgeInsets.fromLTRB(Space.xl, Space.sm, Space.xl, Space.xl), children: [
            FadeSlideIn(child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SectionTitle("Today's periods", trailing: StatusBadge(today, tone: Tone.info)),
              if (periods.isEmpty) Text('No periods today. Enjoy the day!', style: TextStyle(color: c.text2)),
              for (final p in periods) Padding(
                padding: const EdgeInsets.only(bottom: Space.md),
                child: Row(children: [
                  AppAvatar('${p['period']}', size: 38),
                  const SizedBox(width: Space.md),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p['subject'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('Class ${p['class']}', style: TextStyle(color: c.text2, fontSize: 12)),
                  ])),
                  Text('Period ${p['period']}', style: TextStyle(color: c.text3, fontSize: 12)),
                ]),
              ),
            ]))),
            const SizedBox(height: Space.lg),
            FadeSlideIn(delayMs: 80, child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionTitle('Notices'),
              if (notices.isEmpty) Text('No notices.', style: TextStyle(color: c.text2)),
              for (final n in notices) Padding(
                padding: const EdgeInsets.only(bottom: Space.md),
                child: Row(children: [
                  Icon(Icons.campaign_rounded, color: c.brandText, size: 20), const SizedBox(width: Space.md),
                  Expanded(child: Text(n['title'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
                ]),
              ),
            ]))),
            const SizedBox(height: Space.lg),
            FadeSlideIn(delayMs: 160, child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SectionTitle('My leave', trailing: AppButton(label: 'Apply', icon: Icons.add_rounded, height: 36, onPressed: () async {
                final ok = await showDialog<bool>(context: context, builder: (_) => const _LeaveDialog());
                if (ok == true) { if (context.mounted) toast(context, 'Leave request sent'); await reload(); }
              })),
              if (leaves.isEmpty) Text('No leave requests.', style: TextStyle(color: c.text2)),
              for (final l in leaves) Padding(
                padding: const EdgeInsets.only(bottom: Space.md),
                child: Row(children: [
                  Expanded(child: Text('${niceDate(l['from'] as String)} to ${niceDate(l['to'] as String)}', style: const TextStyle(fontWeight: FontWeight.w600))),
                  StatusBadge(l['status'] as String, tone: l['status'] == 'APPROVED' ? Tone.ok : l['status'] == 'REJECTED' ? Tone.bad : Tone.warn),
                ]),
              ),
            ]))),
          ]),
        );
      },
    );
  }
}

class _LeaveDialog extends StatefulWidget {
  const _LeaveDialog();
  @override
  State<_LeaveDialog> createState() => _LeaveDialogState();
}

class _LeaveDialogState extends State<_LeaveDialog> {
  String _from = todayIso(), _to = todayIso();
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;
  @override
  void dispose() { _reason.dispose(); super.dispose(); }

  Future<void> _send() async {
    setState(() { _busy = true; _error = null; });
    try {
      await context.api.post('/leaves', {'from': _from, 'to': _to, 'reason': _reason.text});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _error = errText(e); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Apply for leave'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: AppButton(label: 'From ${niceDate(_from)}', icon: Icons.event_rounded, kind: BtnKind.secondary, onPressed: () async { final d = await _pickDate(context, initial: _from); if (d != null) setState(() { _from = d; if (_to.compareTo(d) < 0) _to = d; }); })),
            const SizedBox(width: Space.sm),
            Expanded(child: AppButton(label: 'To ${niceDate(_to)}', icon: Icons.event_rounded, kind: BtnKind.secondary, onPressed: () async { final d = await _pickDate(context, initial: _to); if (d != null) setState(() => _to = d); })),
          ]),
          LabeledField('Reason', _reason, maxLines: 3),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: Space.md), child: Text(_error!, style: TextStyle(color: context.c.badText, fontWeight: FontWeight.w600))),
        ])),
        actions: [TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancel')), AppButton(label: 'Send request', loading: _busy, onPressed: _send)],
      );
}

// ======================= class picker mixin =======================
class _ClassLoader extends StatelessWidget {
  const _ClassLoader({required this.builder});
  final Widget Function(BuildContext, List<String>) builder;
  @override
  Widget build(BuildContext context) => Loader<Json>(
        load: () => context.api.get('/classes'),
        builder: (context, d, _) {
          final names = d.list('classes').map((x) => x['name'] as String).toList();
          if (names.isEmpty) return const EmptyState(icon: Icons.class_outlined, title: 'No classes yet');
          return builder(context, names);
        },
      );
}

// ======================= ATTENDANCE =======================
class TeacherAttendance extends StatelessWidget {
  const TeacherAttendance({super.key});
  @override
  Widget build(BuildContext context) => _ClassLoader(builder: (_, names) => _AttendanceBody(classes: names));
}

class _AttendanceBody extends StatefulWidget {
  const _AttendanceBody({required this.classes});
  final List<String> classes;
  @override
  State<_AttendanceBody> createState() => _AttendanceBodyState();
}

class _AttendanceBodyState extends State<_AttendanceBody> {
  late String _cls = widget.classes.first;
  String _date = todayIso();
  List<Json> _students = [];
  final Set<String> _absent = {};
  bool _loading = true, _saving = false;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final r = await Future.wait([context.api.get('/students', query: {'class': _cls}), context.api.get('/attendance', query: {'class': _cls, 'date': _date})]);
      final rec = r[1]['record'] as Json?;
      if (!mounted) return;
      setState(() {
        _students = r[0].list('students');
        _absent..clear()..addAll(((rec?['absent'] as List?) ?? const []).cast<String>());
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _error = errText(e); _loading = false; });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final r = await context.api.post('/attendance', {'class': _cls, 'date': _date, 'absent': _absent.toList()});
      if (mounted) toast(context, 'Saved: ${r['present']} present, ${r['absent']} absent');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final present = _students.length - _absent.length;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.xl, vertical: Space.sm),
        child: Row(children: [
          ClassDropdown(classes: widget.classes, value: _cls, onChanged: (v) { _cls = v; _load(); }),
          const SizedBox(width: Space.md),
          Expanded(child: AppButton(label: niceDate(_date), icon: Icons.event_rounded, kind: BtnKind.secondary, onPressed: () async { final d = await _pickDate(context, pastOnly: true, initial: _date); if (d != null) { _date = d; _load(); } })),
        ]),
      ),
      Expanded(
        child: _loading ? const SkeletonList() : _error != null ? ErrorState(message: _error!, onRetry: _load) : ListView(padding: const EdgeInsets.fromLTRB(Space.xl, Space.sm, Space.xl, Space.lg), children: [
          FadeSlideIn(child: AppCard(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Class $_cls', style: TextStyle(color: c.text2, fontSize: 12)),
              Text('$present present', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ]),
            StatusBadge('${_absent.length} absent', tone: _absent.isEmpty ? Tone.ok : Tone.bad),
            AppButton(label: 'All present', kind: BtnKind.ghost, height: 36, onPressed: () => setState(_absent.clear)),
          ]))),
          const SizedBox(height: Space.md),
          AppCard(padding: const EdgeInsets.symmetric(horizontal: Space.lg), child: Column(children: [
            for (var i = 0; i < _students.length; i++) Container(
              padding: const EdgeInsets.symmetric(vertical: Space.sm),
              decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: c.border))),
              child: Row(children: [
                AppAvatar('${_students[i]['roll']}', size: 36),
                const SizedBox(width: Space.md),
                Expanded(child: Text(_students[i]['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600))),
                _PA(label: 'P', on: !_absent.contains(_students[i]['id']), good: true, onTap: () => setState(() => _absent.remove(_students[i]['id']))),
                const SizedBox(width: 6),
                _PA(label: 'A', on: _absent.contains(_students[i]['id']), good: false, onTap: () => setState(() => _absent.add(_students[i]['id'] as String))),
              ]),
            ),
          ])),
          const SizedBox(height: Space.lg),
          AppButton(label: 'Save attendance', icon: Icons.check_rounded, expand: true, height: 48, loading: _saving, onPressed: _students.isEmpty ? null : _save),
        ]),
      ),
    ]);
  }
}

class _PA extends StatelessWidget {
  const _PA({required this.label, required this.on, required this.good, required this.onTap});
  final String label;
  final bool on, good;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final bg = on ? (good ? c.ok : c.bad) : c.surface;
    final fg = on ? (good ? Colors.white : c.onBad) : c.text2;
    return Semantics(
      button: true, selected: on, label: good ? 'Present' : 'Absent',
      child: PressScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160), width: 44, height: 44, alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(Radii.md), border: Border.all(color: on ? bg : c.border2)),
          child: Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }
}

// ======================= MARKS =======================
class TeacherMarks extends StatelessWidget {
  const TeacherMarks({super.key});
  @override
  Widget build(BuildContext context) => _ClassLoader(builder: (_, names) => _MarksBody(classes: names));
}

class _MarksBody extends StatefulWidget {
  const _MarksBody({required this.classes});
  final List<String> classes;
  @override
  State<_MarksBody> createState() => _MarksBodyState();
}

class _MarksBodyState extends State<_MarksBody> {
  late String _cls = widget.classes.first;
  List<Json> _tests = [], _students = [];
  Json? _test;
  final Map<String, TextEditingController> _ctl = {};
  bool _loading = true, _saving = false;
  String? _error;

  @override
  void initState() { super.initState(); _loadClass(); }

  @override
  void dispose() { for (final c in _ctl.values) { c.dispose(); } super.dispose(); }

  Future<void> _loadClass({String? selectId}) async {
    setState(() { _loading = true; _error = null; });
    try {
      final r = await Future.wait([context.api.get('/tests', query: {'class': _cls}), context.api.get('/students', query: {'class': _cls})]);
      _tests = r[0].list('tests'); _students = r[1].list('students');
      _test = _tests.isEmpty ? null : _tests.firstWhere((t) => t['id'] == selectId, orElse: () => _tests.first);
      await _loadMarks();
    } catch (e) {
      if (mounted) setState(() { _error = errText(e); _loading = false; });
    }
  }

  Future<void> _loadMarks() async {
    for (final c in _ctl.values) { c.dispose(); }
    _ctl.clear();
    Json saved = {};
    if (_test != null) saved = (await context.api.get('/tests/${_test!['id']}/marks')).obj('marks');
    for (final s in _students) {
      final v = saved[s['id']];
      _ctl[s['id'] as String] = TextEditingController(text: v == null ? '' : (v is num && v == v.roundToDouble() ? v.round().toString() : '$v'));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final max = (_test!['max'] as num);
    final marks = <String, num>{};
    for (final e in _ctl.entries) {
      final t = e.value.text.trim();
      if (t.isEmpty) continue;
      final n = num.tryParse(t);
      if (n == null || n < 0 || n > max) { toast(context, 'Marks must be between 0 and ${max.round()}'); return; }
      marks[e.key] = n;
    }
    if (marks.isEmpty) { toast(context, 'Enter at least one mark'); return; }
    setState(() => _saving = true);
    try {
      final r = await context.api.post('/tests/${_test!['id']}/marks', {'marks': marks});
      if (mounted) toast(context, 'Saved marks for ${r['saved']} students');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _newTest() async {
    final created = await showDialog<Json>(context: context, builder: (_) => _NewTestDialog(cls: _cls));
    if (created != null) await _loadClass(selectId: created['id'] as String);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.xl, vertical: Space.sm),
        child: Row(children: [
          ClassDropdown(classes: widget.classes, value: _cls, onChanged: (v) { _cls = v; _loadClass(); }),
          const SizedBox(width: Space.md),
          Expanded(child: AppButton(label: 'New test', icon: Icons.add_rounded, kind: BtnKind.secondary, onPressed: _newTest)),
        ]),
      ),
      if (_tests.isNotEmpty) Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
        child: ChipRow(items: [for (final t in _tests) '${t['subject']} - ${t['exam']}'], selected: _test == null ? '' : '${_test!['subject']} - ${_test!['exam']}', onSelect: (v) {
          final idx = _tests.indexWhere((t) => '${t['subject']} - ${t['exam']}' == v);
          if (idx >= 0) { setState(() { _test = _tests[idx]; _loading = true; }); _loadMarks(); }
        }),
      ),
      Expanded(
        child: _loading ? const SkeletonList() : _error != null ? ErrorState(message: _error!, onRetry: _loadClass)
            : _test == null ? EmptyState(icon: Icons.edit_note_rounded, title: 'No tests for Class $_cls', message: 'Create a test to start entering marks.', action: AppButton(label: 'New test', icon: Icons.add_rounded, onPressed: _newTest))
            : ListView(padding: const EdgeInsets.fromLTRB(Space.xl, Space.md, Space.xl, Space.lg), children: [
                AppCard(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${_test!['subject']} - ${_test!['exam']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${_test!['type']} - ${niceDate(_test!['date'] as String)}', style: TextStyle(color: c.text2, fontSize: 12)),
                  ]),
                  StatusBadge('Max ${(_test!['max'] as num).round()}', tone: Tone.info),
                ])),
                const SizedBox(height: Space.md),
                AppCard(padding: const EdgeInsets.symmetric(horizontal: Space.lg), child: Column(children: [
                  for (var i = 0; i < _students.length; i++) Container(
                    padding: const EdgeInsets.symmetric(vertical: Space.sm),
                    decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: c.border))),
                    child: Row(children: [
                      AppAvatar('${_students[i]['roll']}', size: 36), const SizedBox(width: Space.md),
                      Expanded(child: Text(_students[i]['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600))),
                      SizedBox(width: 76, child: TextField(controller: _ctl[_students[i]['id']], keyboardType: const TextInputType.numberWithOptions(decimal: true), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16), decoration: const InputDecoration(hintText: '-', contentPadding: EdgeInsets.symmetric(vertical: 10)))),
                    ]),
                  ),
                ])),
                const SizedBox(height: Space.lg),
                AppButton(label: 'Save marks', icon: Icons.check_rounded, expand: true, height: 48, loading: _saving, onPressed: _save),
              ]),
      ),
    ]);
  }
}

class _NewTestDialog extends StatefulWidget {
  const _NewTestDialog({required this.cls});
  final String cls;
  @override
  State<_NewTestDialog> createState() => _NewTestDialogState();
}

class _NewTestDialogState extends State<_NewTestDialog> {
  late final _subject = TextEditingController(text: (context.session.user?['subject'] ?? '') as String);
  final _exam = TextEditingController(), _max = TextEditingController(text: '25');
  String _type = 'WEEKLY', _date = todayIso();
  bool _busy = false;
  String? _error;
  @override
  void dispose() { _subject.dispose(); _exam.dispose(); _max.dispose(); super.dispose(); }

  Future<void> _create() async {
    setState(() { _busy = true; _error = null; });
    try {
      final r = await context.api.post('/tests', {'class': widget.cls, 'subject': _subject.text, 'exam': _exam.text, 'type': _type, 'max': num.tryParse(_max.text) ?? 0, 'date': _date});
      if (mounted) Navigator.pop(context, r.obj('test'));
    } catch (e) {
      if (mounted) setState(() { _error = errText(e); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('New test - Class ${widget.cls}'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          LabeledField('Subject', _subject),
          LabeledField('Exam name', _exam, hint: 'e.g. Weekly Test 12 or Half Yearly'),
          const FieldLabel('Type'),
          DropdownButtonFormField<String>(value: _type, items: const [DropdownMenuItem(value: 'WEEKLY', child: Text('Weekly')), DropdownMenuItem(value: 'MONTHLY', child: Text('Monthly')), DropdownMenuItem(value: 'EXAM', child: Text('Exam'))], onChanged: (v) => setState(() => _type = v ?? 'WEEKLY')),
          LabeledField('Maximum marks', _max, keyboard: TextInputType.number),
          const FieldLabel('Date'),
          AppButton(label: niceDate(_date), icon: Icons.event_rounded, kind: BtnKind.secondary, onPressed: () async { final d = await _pickDate(context, initial: _date); if (d != null) setState(() => _date = d); }),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: Space.md), child: Text(_error!, style: TextStyle(color: context.c.badText, fontWeight: FontWeight.w600))),
        ])),
        actions: [TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')), AppButton(label: 'Create test', loading: _busy, onPressed: _create)],
      );
}

// ======================= HOMEWORK =======================
class TeacherHomework extends StatelessWidget {
  const TeacherHomework({super.key});
  @override
  Widget build(BuildContext context) => _ClassLoader(builder: (_, names) => _HomeworkBody(classes: names));
}

class _HomeworkBody extends StatefulWidget {
  const _HomeworkBody({required this.classes});
  final List<String> classes;
  @override
  State<_HomeworkBody> createState() => _HomeworkBodyState();
}

class _HomeworkBodyState extends State<_HomeworkBody> {
  late String _cls = widget.classes.first;
  late Future<Json> _f = context.api.get('/homework', query: {'class': _cls});
  void _refresh() => setState(() => _f = context.api.get('/homework', query: {'class': _cls}));

  Future<void> _add() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => _HomeworkDialog(cls: _cls));
    if (ok == true) { _refresh(); if (mounted) toast(context, 'Homework posted'); }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.xl, vertical: Space.sm),
        child: Row(children: [
          ClassDropdown(classes: widget.classes, value: _cls, onChanged: (v) { _cls = v; _refresh(); }),
          const SizedBox(width: Space.md),
          Expanded(child: AppButton(label: 'Add homework', icon: Icons.add_rounded, onPressed: _add)),
        ]),
      ),
      Expanded(child: FutureBuilder<Json>(
        future: _f,
        builder: (context, snap) {
          if (snap.hasError) return ErrorState(message: errText(snap.error!), onRetry: _refresh);
          if (!snap.hasData) return const SkeletonList();
          final list = snap.data!.list('homework');
          if (list.isEmpty) return const EmptyState(icon: Icons.menu_book_outlined, title: 'No homework yet', message: 'Homework you post will show here and in the parents app.');
          return ListView(padding: const EdgeInsets.fromLTRB(Space.xl, Space.sm, Space.xl, Space.xl), children: [
            for (final (i, h) in list.indexed) Padding(
              padding: const EdgeInsets.only(bottom: Space.md),
              child: FadeSlideIn(delayMs: i < 8 ? i * 60 : 0, child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(h['subject'] as String, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  StatusBadge('Due ${niceDate(h['due'] as String)}', tone: Tone.warn),
                ]),
                const SizedBox(height: 6),
                Text(h['text'] as String, style: TextStyle(color: c.text2, height: 1.45)),
              ]))),
            ),
          ]);
        },
      )),
    ]);
  }
}

class _HomeworkDialog extends StatefulWidget {
  const _HomeworkDialog({required this.cls});
  final String cls;
  @override
  State<_HomeworkDialog> createState() => _HomeworkDialogState();
}

class _HomeworkDialogState extends State<_HomeworkDialog> {
  late final _subject = TextEditingController(text: (context.session.user?['subject'] ?? '') as String);
  final _text = TextEditingController();
  String _due = isoDate(DateTime.now().add(const Duration(days: 1)));
  bool _busy = false;
  String? _error;
  @override
  void dispose() { _subject.dispose(); _text.dispose(); super.dispose(); }

  Future<void> _post() async {
    setState(() { _busy = true; _error = null; });
    try {
      await context.api.post('/homework', {'class': widget.cls, 'subject': _subject.text, 'text': _text.text, 'due': _due});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _error = errText(e); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Homework - Class ${widget.cls}'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          LabeledField('Subject', _subject),
          LabeledField('What to do', _text, maxLines: 3),
          const FieldLabel('Due date'),
          AppButton(label: niceDate(_due), icon: Icons.event_rounded, kind: BtnKind.secondary, onPressed: () async { final d = await _pickDate(context, initial: _due); if (d != null) setState(() => _due = d); }),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: Space.md), child: Text(_error!, style: TextStyle(color: context.c.badText, fontWeight: FontWeight.w600))),
        ])),
        actions: [TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancel')), AppButton(label: 'Post homework', loading: _busy, onPressed: _post)],
      );
}
