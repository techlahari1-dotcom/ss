import 'package:flutter/material.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../theme/tokens.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';

// ======================= HOME =======================
class ParentHome extends StatelessWidget {
  const ParentHome({super.key});
  @override
  Widget build(BuildContext context) {
    final api = context.api; final sid = context.session.studentId; final c = context.c;
    return Loader<List<Json>>(
      load: () => Future.wait([api.get('/students/$sid'), api.get('/fees'), api.get('/homework'), api.get('/notices')]),
      builder: (context, d, reload) {
        final s = d[0].obj('student'); final a = d[0].obj('attendance');
        final dueNow = d[1].list('fees').where((f) => f['status'] == 'DUE').toList();
        final homework = d[2].list('homework').take(3).toList();
        final notice = d[3].list('notices').isEmpty ? null : d[3].list('notices').first;
        final percent = (a['percent'] ?? 0) as num;
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(padding: const EdgeInsets.fromLTRB(Space.xl, Space.sm, Space.xl, Space.xl), children: [
            FadeSlideIn(child: Container(
              padding: const EdgeInsets.all(Space.xl),
              decoration: BoxDecoration(color: c.brand, borderRadius: BorderRadius.circular(Radii.lg)),
              child: Row(children: [
                ProgressRing(fraction: percent / 100, color: c.sun, track: Colors.white24, label: '$percent%', labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
                const SizedBox(width: Space.lg),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['name'] as String, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                  Text('Class ${s['class']} - Roll ${s['roll']}', style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 6),
                  Text('Present ${a['present']} of ${a['total']} days', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                ])),
              ]),
            )),
            const SizedBox(height: Space.lg),
            FadeSlideIn(delayMs: 80, child: AppCard(child: Row(children: [
              Container(width: 44, height: 44, decoration: BoxDecoration(color: dueNow.isEmpty ? c.okTint : c.badTint, borderRadius: BorderRadius.circular(Radii.md)), child: Icon(dueNow.isEmpty ? Icons.check_circle_rounded : Icons.currency_rupee_rounded, color: dueNow.isEmpty ? c.okText : c.badText)),
              const SizedBox(width: Space.lg),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(dueNow.isEmpty ? 'All fees paid' : 'Fee due', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(dueNow.isEmpty ? 'Nothing is pending.' : '${inr(dueNow.fold<num>(0, (a, f) => a + (f['amount'] as num)))} for ${dueNow.map((f) => monthShort(f['month'] as String)).join(', ')}', style: TextStyle(color: c.text2, fontSize: 13)),
              ])),
              if (dueNow.isNotEmpty) const StatusBadge('Pay at office', tone: Tone.bad),
            ]))),
            const SizedBox(height: Space.lg),
            FadeSlideIn(delayMs: 160, child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionTitle('Homework'),
              if (homework.isEmpty) Text('No homework right now.', style: TextStyle(color: c.text2)),
              for (final h in homework) Padding(
                padding: const EdgeInsets.only(bottom: Space.md),
                child: Row(children: [
                  AppAvatar((h['subject'] as String).substring(0, 1), size: 38), const SizedBox(width: Space.md),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(h['subject'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(h['text'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.text2, fontSize: 12)),
                  ])),
                  StatusBadge(niceDate(h['due'] as String), tone: Tone.warn),
                ]),
              ),
            ]))),
            if (notice != null) ...[
              const SizedBox(height: Space.lg),
              FadeSlideIn(delayMs: 240, child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SectionTitle('Latest notice'),
                Text(notice['title'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(notice['body'] as String, style: TextStyle(color: c.text2, height: 1.45)),
              ]))),
            ],
          ]),
        );
      },
    );
  }
}

// ======================= RESULTS =======================
class ParentResults extends StatefulWidget {
  const ParentResults({super.key});
  @override
  State<ParentResults> createState() => _ParentResultsState();
}

class _ParentResultsState extends State<ParentResults> {
  String _exam = '';
  late Future<Json> _f = _fetch();

  Future<Json> _fetch() async {
    final api = context.api;
    final s = await api.get('/students/${context.session.studentId}');
    final cls = s.obj('student')['class'] as String;
    final tests = (await api.get('/tests')).list('tests');
    final exams = <String>[];
    for (final t in tests) { final e = t['exam'] as String; if (!exams.contains(e)) exams.add(e); }
    if (!exams.contains(_exam)) _exam = exams.isEmpty ? '' : exams.first;
    final sheet = _exam.isEmpty ? <String, dynamic>{} : await api.get('/marksheet', query: {'class': cls, 'exam': _exam});
    return {'exams': exams, 'sheet': sheet};
  }

  void _refresh() => setState(() => _f = _fetch());

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<Json>(
      future: _f,
      builder: (context, snap) {
        if (snap.hasError) return ErrorState(message: errText(snap.error!), onRetry: _refresh);
        if (!snap.hasData) return const SkeletonList();
        final exams = (snap.data!['exams'] as List).cast<String>();
        final sheet = snap.data!.obj('sheet'); final rows = sheet.list('rows');
        if (exams.isEmpty || rows.isEmpty) return const EmptyState(icon: Icons.emoji_events_outlined, title: 'No results yet', message: 'Results appear here after the teacher saves marks.');
        final r = rows.first; final subjects = ((sheet['subjects'] as List?) ?? const []).cast<String>();
        final passed = r['result'] == 'PASS';
        return ListView(padding: const EdgeInsets.fromLTRB(Space.xl, Space.sm, Space.xl, Space.xl), children: [
          ChipRow(items: exams, selected: _exam, onSelect: (v) { _exam = v; _refresh(); }),
          const SizedBox(height: Space.lg),
          FadeSlideIn(child: AppCard(child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_exam, style: TextStyle(color: c.text2, fontSize: 13)),
              CountUp(value: (r['percent'] as num), format: (n) => '${n.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
              const SizedBox(height: 6),
              Row(children: [StatusBadge(passed ? 'Pass' : 'Fail', tone: passed ? Tone.ok : Tone.bad), const SizedBox(width: 6), StatusBadge('${r['division']} division', tone: Tone.info)]),
            ])),
            Column(children: [
              Container(width: 64, height: 64, decoration: BoxDecoration(color: c.sun, shape: BoxShape.circle), child: const Icon(Icons.emoji_events_rounded, color: Color(0xFF0B1220), size: 30)),
              const SizedBox(height: 6),
              Text('Rank ${r['rank']}', style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
          ]))),
          const SizedBox(height: Space.lg),
          FadeSlideIn(delayMs: 100, child: AppCard(child: Column(children: [
            for (final (i, s) in subjects.indexed) Padding(
              padding: const EdgeInsets.only(bottom: Space.lg),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(s, style: const TextStyle(fontWeight: FontWeight.w600)), Text('${r.obj('subjects')[s] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w800))]),
                const SizedBox(height: 6),
                GrowBar(fraction: (((r.obj('subjects')[s] ?? 0) as num) / ((r['max'] as num) / subjects.length)), color: i.isEven ? c.brand : c.ok, track: c.sunken),
              ]),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('Total', style: TextStyle(color: c.text2)), Text('${r['total']} / ${r['max']}', style: const TextStyle(fontWeight: FontWeight.w800))]),
          ]))),
        ]);
      },
    );
  }
}

// ======================= FEES =======================
class ParentFees extends StatelessWidget {
  const ParentFees({super.key});
  @override
  Widget build(BuildContext context) => Loader<Json>(
        load: () => context.api.get('/fees'),
        builder: (context, d, reload) {
          final c = context.c;
          final fees = d.list('fees'); final t = d.obj('totals');
          final due = fees.where((f) => f['status'] == 'DUE').toList();
          final paid = fees.where((f) => f['status'] == 'PAID' && f['receiptNo'] != null).toList().reversed.toList();
          (Color, Color) tone(String s) => switch (s) { 'PAID' => (c.okTint, c.okText), 'DUE' => (c.badTint, c.badText), 'UPCOMING' => (c.infoTint, c.infoText), _ => (c.sunken, c.text3) };
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.fromLTRB(Space.xl, Space.sm, Space.xl, Space.xl), children: [
              FadeSlideIn(child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Due now', style: TextStyle(color: c.text2, fontSize: 13)),
                    CountUp(value: (t['due'] ?? 0) as num, format: inr, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
                  ]),
                  StatusBadge(due.isEmpty ? 'All clear' : due.map((f) => monthShort(f['month'] as String)).join(', '), tone: due.isEmpty ? Tone.ok : Tone.bad),
                ]),
                const SizedBox(height: Space.md),
                Text(due.isEmpty ? 'Thank you! No fee is pending.' : 'Please pay at the school office. Your receipt will appear here.', style: TextStyle(color: c.text2, fontSize: 13)),
              ]))),
              const SizedBox(height: Space.lg),
              FadeSlideIn(delayMs: 100, child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SectionTitle('This session'),
                GridView.count(
                  crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.7,
                  children: [for (final f in fees) Container(alignment: Alignment.center, decoration: BoxDecoration(color: tone(f['status'] as String).$1, borderRadius: BorderRadius.circular(Radii.md)), child: Text(monthShort(f['month'] as String), style: TextStyle(color: tone(f['status'] as String).$2, fontWeight: FontWeight.w700, fontSize: 12)))],
                ),
              ]))),
              const SizedBox(height: Space.lg),
              FadeSlideIn(delayMs: 180, child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SectionTitle('Receipts'),
                if (paid.isEmpty) Text('No receipts yet.', style: TextStyle(color: c.text2)),
                for (final f in paid.take(8)) Padding(
                  padding: const EdgeInsets.only(bottom: Space.md),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(monthShort(f['month'] as String), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('Receipt #${f['receiptNo']}${f['paidOn'] == null ? '' : ' - ${niceDate(f['paidOn'] as String)}'}', style: TextStyle(color: c.text3, fontSize: 12)),
                    ])),
                    StatusBadge(inr(f['amount'] as num), tone: Tone.ok),
                  ]),
                ),
              ]))),
            ]),
          );
        },
      );
}
