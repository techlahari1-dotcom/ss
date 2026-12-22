import 'package:flutter/material.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../theme/tokens.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';

class TimetablePage extends StatefulWidget {
  const TimetablePage({super.key});
  @override
  State<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<TimetablePage> {
  String _cls = '';
  late Future<Json> _f = _fetch();

  Future<Json> _fetch() async {
    final api = context.api;
    final classes = (await api.get('/classes')).list('classes').map((x) => x['name'] as String).toList();
    if (_cls.isEmpty && classes.isNotEmpty) _cls = classes.first;
    final res = await Future.wait([api.get('/timetable', query: {'class': _cls}), if (context.session.isAdmin) api.get('/teachers')]);
    return {'classes': classes, 'periods': res[0].list('periods'), 'teachers': context.session.isAdmin ? res[1].list('teachers') : <Json>[]};
  }

  void _refresh() => setState(() => _f = _fetch());

  Future<void> _cell(String day, int period, Json? existing, List<Json> teachers) async {
    if (!context.session.isAdmin) return;
    if (existing != null) {
      final ok = await confirm(context, 'Remove this period?', '${existing['subject']} - ${existing['teacherName']} on $day, period $period', confirmLabel: 'Remove', danger: true);
      if (!ok || !mounted) return;
      try { await context.api.delete('/timetable/${existing['id']}'); _refresh(); } catch (e) { if (mounted) toast(context, errText(e)); }
      return;
    }
    final added = await showDialog<bool>(context: context, builder: (_) => _AddPeriod(cls: _cls, day: day, period: period, teachers: teachers));
    if (added == true) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tints = [(c.brandTint, c.brandText), (c.okTint, c.okText), (c.sunTint, c.sunText), (c.infoTint, c.infoText), (c.badTint, c.badText)];
    return PageBody(
      child: FutureBuilder<Json>(
        future: _f,
        builder: (context, snap) {
          if (snap.hasError) return ErrorState(message: errText(snap.error!), onRetry: _refresh);
          if (!snap.hasData) return const SkeletonList();
          final classes = (snap.data!['classes'] as List).cast<String>();
          final periods = snap.data!.list('periods');
          final teachers = snap.data!.list('teachers');
          final subjects = <String>[];
          for (final p in periods) { if (!subjects.contains(p['subject'])) subjects.add(p['subject'] as String); }
          Json? at(String d, int p) { for (final x in periods) { if (x['day'] == d && x['period'] == p) return x; } return null; }
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ClassDropdown(classes: classes, value: _cls, onChanged: (v) { _cls = v; _refresh(); }),
              const SizedBox(width: Space.lg),
              if (context.session.isAdmin) Expanded(child: Text('Tap an empty slot to add a period. Tap a period to remove it.', style: TextStyle(color: c.text3, fontSize: 12))),
            ]),
            const SizedBox(height: Space.lg),
            AppCard(
              padding: const EdgeInsets.all(Space.md),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 820),
                  child: Column(children: [
                    Row(children: [
                      const SizedBox(width: 72),
                      for (final d in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']) Expanded(child: Padding(padding: const EdgeInsets.all(6), child: Text(d.toUpperCase(), style: TextStyle(color: c.text2, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6)))),
                    ]),
                    for (var p = 1; p <= 6; p++) Row(children: [
                      SizedBox(width: 72, child: Text('Period $p', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                      for (final d in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']) Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Builder(builder: (context) {
                            final e = at(d, p);
                            final t = e == null ? null : tints[subjects.indexOf(e['subject'] as String) % tints.length];
                            return FadeSlideIn(
                              delayMs: ((p - 1) * 6 + ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'].indexOf(d)) * 15, dy: 8,
                              child: PressScale(
                                onTap: () => _cell(d, p, e, teachers),
                                child: Container(
                                  height: 64, padding: const EdgeInsets.all(Space.sm), alignment: Alignment.centerLeft,
                                  decoration: BoxDecoration(color: t?.$1 ?? c.sunken, borderRadius: BorderRadius.circular(Radii.md)),
                                  child: e == null ? Icon(Icons.add_rounded, color: c.text3, size: 18) : Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(e['subject'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: t!.$2, fontWeight: FontWeight.w700, fontSize: 13)),
                                    Text(e['teacherName'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.$2, fontSize: 11)),
                                  ]),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ]),
                  ]),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _AddPeriod extends StatefulWidget {
  const _AddPeriod({required this.cls, required this.day, required this.period, required this.teachers});
  final String cls, day;
  final int period;
  final List<Json> teachers;
  @override
  State<_AddPeriod> createState() => _AddPeriodState();
}

class _AddPeriodState extends State<_AddPeriod> {
  final _subject = TextEditingController();
  String? _teacher;
  bool _busy = false;
  String? _error;

  @override
  void initState() { super.initState(); if (widget.teachers.isNotEmpty) { _teacher = widget.teachers.first['id'] as String; _subject.text = widget.teachers.first['subject'] as String; } }

  @override
  void dispose() { _subject.dispose(); super.dispose(); }

  Future<void> _save() async {
    setState(() { _busy = true; _error = null; });
    try {
      await context.api.post('/timetable', {'class': widget.cls, 'day': widget.day, 'period': widget.period, 'subject': _subject.text, 'teacherId': _teacher});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _error = errText(e); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Class ${widget.cls} - ${widget.day}, period ${widget.period}'),
        content: SizedBox(width: 380, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const FieldLabel('Teacher'),
          DropdownButtonFormField<String>(
            value: _teacher, isExpanded: true,
            items: [for (final t in widget.teachers) DropdownMenuItem(value: t['id'] as String, child: Text('${t['name']} (${t['subject']})'))],
            onChanged: (v) => setState(() { _teacher = v; final t = widget.teachers.firstWhere((x) => x['id'] == v); _subject.text = t['subject'] as String; }),
          ),
          LabeledField('Subject', _subject),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: Space.md), child: Text(_error!, style: TextStyle(color: context.c.badText, fontWeight: FontWeight.w600))),
        ])),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          AppButton(label: 'Add period', loading: _busy, onPressed: _teacher == null ? null : _save),
        ],
      );
}
