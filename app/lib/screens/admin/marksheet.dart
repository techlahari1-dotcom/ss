import 'package:flutter/material.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../theme/tokens.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';

class MarksheetPage extends StatelessWidget {
  const MarksheetPage({super.key});
  @override
  Widget build(BuildContext context) => Loader<Json>(
        load: () => context.api.get('/classes'),
        builder: (context, d, _) => MarksheetView(classes: d.list('classes').map((x) => x['name'] as String).toList()),
      );
}

/// Class and exam pickers plus the ranked table. Admin picks any class.
class MarksheetView extends StatefulWidget {
  const MarksheetView({super.key, required this.classes, this.lockedClass});
  final List<String> classes;
  final String? lockedClass;
  @override
  State<MarksheetView> createState() => _MarksheetViewState();
}

class _MarksheetViewState extends State<MarksheetView> {
  late String _cls = widget.lockedClass ?? (widget.classes.isEmpty ? '' : widget.classes.first);
  String _exam = '';
  late Future<Json> _f = _fetch();

  Future<Json> _fetch() async {
    if (_cls.isEmpty) return {'exams': <String>[], 'sheet': <String, dynamic>{}};
    final api = context.api;
    final tests = (await api.get('/tests', query: {'class': _cls})).list('tests');
    final exams = <String>[];
    for (final t in tests) { final e = t['exam'] as String; if (!exams.contains(e)) exams.add(e); }
    final exam = exams.contains(_exam) ? _exam : (exams.isEmpty ? '' : exams.first);
    _exam = exam;
    final sheet = exam.isEmpty ? <String, dynamic>{} : await api.get('/marksheet', query: {'class': _cls, 'exam': exam});
    return {'exams': exams, 'sheet': sheet};
  }

  void _refresh() => setState(() => _f = _fetch());

  Tone _divTone(String d) => switch (d) { 'First' => Tone.ok, 'Second' => Tone.info, 'Third' => Tone.warn, _ => Tone.bad };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PageBody(
      child: FutureBuilder<Json>(
        future: _f,
        builder: (context, snap) {
          final exams = snap.hasData ? (snap.data!['exams'] as List).cast<String>() : <String>[];
          final sheet = snap.hasData ? snap.data!.obj('sheet') : <String, dynamic>{};
          final rows = sheet.list('rows');
          final subjects = ((sheet['subjects'] as List?) ?? const []).cast<String>();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: Space.md, runSpacing: Space.md, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (widget.lockedClass == null) ClassDropdown(classes: widget.classes, value: _cls, onChanged: (v) { _cls = v; _exam = ''; _refresh(); }),
              if (exams.isNotEmpty) ChipRow(items: exams, selected: _exam, onSelect: (v) { _exam = v; _refresh(); }),
            ]),
            const SizedBox(height: Space.lg),
            if (snap.hasError) ErrorState(message: errText(snap.error!), onRetry: _refresh)
            else if (!snap.hasData) const SkeletonList()
            else if (rows.isEmpty) const EmptyState(icon: Icons.fact_check_outlined, title: 'No results yet', message: 'Marks will appear here once a teacher saves them.')
            else ...[
              if (widget.lockedClass == null) ResponsiveWrap(minWidth: 240, children: [
                for (var i = 0; i < rows.length && i < 3; i++) FadeSlideIn(delayMs: i * 80, child: AppCard(child: Row(children: [
                  Container(width: 52, height: 52, decoration: BoxDecoration(color: i == 0 ? c.sun : c.brandTint, shape: BoxShape.circle), child: Icon(Icons.emoji_events_rounded, color: i == 0 ? const Color(0xFF0B1220) : c.brandText)),
                  const SizedBox(width: Space.lg),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('RANK ${rows[i]['rank']}', style: TextStyle(color: c.text3, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
                    Text(rows[i]['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    Text('${rows[i]['percent']}% - ${rows[i]['division']} division', style: TextStyle(color: c.text2, fontSize: 12)),
                  ])),
                ]))),
              ]),
              if (widget.lockedClass == null) const SizedBox(height: Space.xl),
              AppCard(
                padding: EdgeInsets.zero,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: 640 + subjects.length * 80),
                    child: Column(children: [
                      _row(c, header: true, cells: ['Rank', 'Student', ...subjects, 'Total', '%', 'Division', 'Result'], subjects: subjects.length),
                      for (var i = 0; i < rows.length; i++) FadeSlideIn(
                        delayMs: i < 12 ? i * 25 : 0, dy: 6,
                        child: _row(c, cells: [
                          '${rows[i]['rank']}', rows[i]['name'] as String,
                          for (final s in subjects) '${(rows[i].obj('subjects')[s] ?? 0)}',
                          '${rows[i]['total']}/${rows[i]['max']}', '${rows[i]['percent']}',
                        ], subjects: subjects.length, tail: [StatusBadge(rows[i]['division'] as String, tone: _divTone(rows[i]['division'] as String)), StatusBadge(rows[i]['result'] as String, tone: rows[i]['result'] == 'PASS' ? Tone.ok : Tone.bad)]),
                      ),
                    ]),
                  ),
                ),
              ),
            ],
          ]);
        },
      ),
    );
  }

  Widget _row(AppColors c, {bool header = false, required List<String> cells, required int subjects, List<Widget>? tail}) {
    TextStyle st = header ? TextStyle(color: c.text2, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5) : const TextStyle(fontWeight: FontWeight.w600);
    Widget cell(String t, double w, {bool left = false}) => SizedBox(width: w, child: Text(header ? t.toUpperCase() : t, maxLines: 1, overflow: TextOverflow.ellipsis, style: st));
    final base = <Widget>[
      cell(cells[0], 56), SizedBox(width: 190, child: Text(header ? cells[1].toUpperCase() : cells[1], maxLines: 1, overflow: TextOverflow.ellipsis, style: header ? st : const TextStyle(fontWeight: FontWeight.w700))),
      for (var i = 0; i < subjects; i++) cell(cells[2 + i], 80),
      cell(cells[2 + subjects], 90), cell(cells[3 + subjects], 64),
    ];
    final end = header ? [cell(cells[4 + subjects], 100), cell(cells[5 + subjects], 80)] : [SizedBox(width: 100, child: Align(alignment: Alignment.centerLeft, child: tail![0])), SizedBox(width: 80, child: Align(alignment: Alignment.centerLeft, child: tail[1]))];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: header ? 12 : 10),
      decoration: BoxDecoration(color: header ? c.sunken : null, border: header ? null : Border(top: BorderSide(color: c.border))),
      child: Row(children: [...base, ...end]),
    );
  }
}
