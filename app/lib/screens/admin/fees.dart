import 'package:flutter/material.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../theme/tokens.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';

class FeesPage extends StatefulWidget {
  const FeesPage({super.key});
  @override
  State<FeesPage> createState() => _FeesPageState();
}

class _FeesPageState extends State<FeesPage> {
  String _status = 'DUE';
  String _cls = '';
  late Future<Json> _f = _fetch();
  final Set<String> _busy = {};

  Future<Json> _fetch() async {
    final api = context.api;
    final r = await Future.wait([
      api.get('/classes'),
      api.get('/fees', query: {if (_status != 'ALL') 'status': _status, if (_cls.isNotEmpty) 'class': _cls}),
    ]);
    return {'classes': r[0].list('classes'), 'fees': r[1].list('fees'), 'totals': r[1].obj('totals')};
  }

  void _refresh() => setState(() => _f = _fetch());

  Future<void> _collect(Json fee) async {
    final ok = await confirm(context, 'Collect fee?', '${fee['studentName']} - ${monthShort(fee['month'] as String)} - ${inr(fee['amount'] as num)}', confirmLabel: 'Collect');
    if (!ok || !mounted) return;
    setState(() => _busy.add(fee['id'] as String));
    try {
      final r = await context.api.post('/fees/${fee['id']}/collect');
      if (!mounted) return;
      _refresh();
      await showDialog<void>(context: context, builder: (_) => _Receipt(receipt: r.obj('receipt')));
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy.remove(fee['id'] as String));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PageBody(
      child: FutureBuilder<Json>(
        future: _f,
        builder: (context, snap) {
          final classes = snap.hasData ? snap.data!.list('classes').map((x) => x['name'] as String).toList() : <String>[];
          final fees = snap.hasData ? snap.data!.list('fees') : <Json>[];
          final t = snap.hasData ? snap.data!.obj('totals') : <String, dynamic>{};
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ResponsiveWrap(minWidth: 220, children: [
              StatCard(icon: Icons.check_circle_rounded, label: 'Collected', value: (t['paid'] ?? 0) as num, format: inr, tone: Tone.ok),
              StatCard(icon: Icons.error_rounded, label: 'Due', value: (t['due'] ?? 0) as num, format: inr, tone: Tone.bad, delayMs: 70),
              StatCard(icon: Icons.schedule_rounded, label: 'Upcoming', value: (t['upcoming'] ?? 0) as num, format: inr, tone: Tone.warn, delayMs: 140),
            ]),
            const SizedBox(height: Space.xl),
            Wrap(spacing: Space.md, runSpacing: Space.md, crossAxisAlignment: WrapCrossAlignment.center, children: [
              ChipRow(items: const ['DUE', 'PAID', 'UPCOMING', 'ALL'], selected: _status, onSelect: (v) { _status = v; _refresh(); }),
              ClassDropdown(classes: classes, value: _cls, allLabel: 'All classes', onChanged: (v) { _cls = v; _refresh(); }),
            ]),
            const SizedBox(height: Space.lg),
            if (snap.hasError) ErrorState(message: errText(snap.error!), onRetry: _refresh)
            else if (!snap.hasData) const SkeletonList()
            else if (fees.isEmpty) const EmptyState(icon: Icons.verified_rounded, title: 'Nothing here', message: 'No fee records match this filter.')
            else AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (var i = 0; i < fees.length && i < 100; i++) Container(
                  padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.md),
                  decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: c.border))),
                  child: Row(children: [
                    AppAvatar(initials((fees[i]['studentName'] ?? '?') as String)),
                    const SizedBox(width: Space.md),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((fees[i]['studentName'] ?? '') as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${fees[i]['admNo']} - Class ${fees[i]['class']} - ${monthShort(fees[i]['month'] as String)}', style: TextStyle(color: c.text3, fontSize: 12)),
                    ])),
                    Text(inr(fees[i]['amount'] as num), style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(width: Space.md),
                    StatusBadge(fees[i]['status'] as String, tone: feeTone(fees[i]['status'] as String)),
                    const SizedBox(width: Space.md),
                    SizedBox(
                      width: 96,
                      child: (fees[i]['status'] == 'PAID' || fees[i]['status'] == 'NA')
                          ? Text(fees[i]['receiptNo'] == null ? '' : '#${fees[i]['receiptNo']}', textAlign: TextAlign.right, style: TextStyle(color: c.text3))
                          : AppButton(label: 'Collect', height: 36, loading: _busy.contains(fees[i]['id']), onPressed: () => _collect(fees[i])),
                    ),
                  ]),
                ),
              ]),
            ),
            if (fees.length > 100) Padding(padding: const EdgeInsets.only(top: Space.md), child: Text('Showing the first 100. Use the filters to narrow down.', style: TextStyle(color: c.text3))),
          ]);
        },
      ),
    );
  }
}

class _Receipt extends StatelessWidget {
  const _Receipt({required this.receipt});
  final Json receipt;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget row(String k, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(k, style: TextStyle(color: c.text2)), Flexible(child: Text(v, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700)))]));
    return AlertDialog(
      title: Row(children: [Icon(Icons.check_circle_rounded, color: c.ok), const SizedBox(width: 8), const Text('Fee received')]),
      content: SizedBox(width: 360, child: Column(mainAxisSize: MainAxisSize.min, children: [
        row('Receipt no.', '#${receipt['no']}'),
        row('Student', '${receipt['studentName']}'),
        row('Class', '${receipt['class']}'),
        row('Month', monthShort(receipt['month'] as String)),
        row('Date', niceDate(receipt['date'] as String)),
        const Divider(height: 24),
        row('Amount', inr(receipt['amount'] as num)),
      ])),
      actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))],
    );
  }
}
