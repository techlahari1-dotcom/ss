import 'package:flutter/material.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../theme/tokens.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.api;
    final principal = context.session.role == 'PRINCIPAL';
    return Loader<List<Json>>(
      load: () => Future.wait([api.get('/dashboard'), api.get('/notices'), if (principal) api.get('/leaves')]),
      builder: (context, data, reload) {
        final d = data[0];
        final att = d.obj('attendanceToday'); final fees = d.obj('fees');
        final notices = data[1].list('notices').take(4).toList();
        final leaves = principal ? data[2].list('leaves').where((l) => l['status'] == 'PENDING').toList() : <Json>[];
        final c = context.c;
        final collected = (fees['collected'] ?? 0) as num; final due = (fees['due'] ?? 0) as num;
        final frac = (collected + due) == 0 ? 0.0 : collected / (collected + due);
        final present = (att['present'] ?? 0) as num; final absent = (att['absent'] ?? 0) as num;
        return PageBody(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ResponsiveWrap(minWidth: 240, children: [
                StatCard(icon: Icons.school_rounded, label: 'Students', value: (d['students'] ?? 0) as num, delayMs: 0),
                StatCard(icon: Icons.groups_rounded, label: 'Teachers', value: (d['teachers'] ?? 0) as num, delayMs: 70),
                StatCard(icon: Icons.how_to_reg_rounded, label: 'Attendance today', value: (att['percent'] ?? 0) as num, format: (n) => '${n.toStringAsFixed(0)}%', tone: Tone.ok, delayMs: 140,
                    badge: StatusBadge('${att['recordedClasses'] ?? 0}/${att['totalClasses'] ?? 0} classes', tone: Tone.neutral)),
                StatCard(icon: Icons.currency_rupee_rounded, label: 'Fees due', value: due, format: inr, tone: Tone.bad, delayMs: 210),
              ]),
              const SizedBox(height: Space.xl),
              ResponsiveWrap(minWidth: 420, children: [
                FadeSlideIn(delayMs: 250, child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SectionTitle('Fee collection'),
                  Text(inr(collected), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
                  Text('collected this session', style: TextStyle(color: c.text2, fontSize: 13)),
                  const SizedBox(height: Space.lg),
                  GrowBar(fraction: frac, color: c.ok, track: c.sunken, height: 12),
                  const SizedBox(height: Space.md),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('${(frac * 100).round()}% of billed', style: TextStyle(color: c.okText, fontWeight: FontWeight.w700)),
                    Text('${inr(due)} due', style: TextStyle(color: c.badText, fontWeight: FontWeight.w700)),
                  ]),
                ]))),
                FadeSlideIn(delayMs: 320, child: AppCard(child: Row(children: [
                  ProgressRing(fraction: ((att['percent'] ?? 0) as num) / 100, color: c.brand, track: c.sunken, label: '${(att['percent'] ?? 0).toString().split('.').first}%'),
                  const SizedBox(width: Space.xl),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Attendance today', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text('${present.round()} present, ${absent.round()} absent', style: TextStyle(color: c.text2)),
                    const SizedBox(height: 4),
                    Text('${att['recordedClasses'] ?? 0} of ${att['totalClasses'] ?? 0} classes marked', style: TextStyle(color: c.text3, fontSize: 12)),
                  ])),
                ]))),
              ]),
              const SizedBox(height: Space.xl),
              ResponsiveWrap(minWidth: 420, children: [
                FadeSlideIn(delayMs: 380, child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SectionTitle('Latest notices'),
                  if (notices.isEmpty) Text('No notices yet.', style: TextStyle(color: c.text2)),
                  for (final n in notices) Padding(
                    padding: const EdgeInsets.only(bottom: Space.md),
                    child: Row(children: [
                      Container(width: 40, height: 40, decoration: BoxDecoration(color: c.brandTint, borderRadius: BorderRadius.circular(Radii.md)), child: Icon(Icons.campaign_rounded, color: c.brandText, size: 20)),
                      const SizedBox(width: Space.md),
                      Expanded(child: Text(n['title'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
                      const SizedBox(width: Space.sm),
                      StatusBadge((n['audience'] as String).replaceFirst('CLASS:', 'Class ').toLowerCase().replaceFirstMapped(RegExp(r'^\w'), (m) => m[0]!.toUpperCase())),
                    ]),
                  ),
                ]))),
                if (principal) FadeSlideIn(delayMs: 440, child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SectionTitle('Leave requests', trailing: leaves.isEmpty ? null : StatusBadge('${leaves.length} pending', tone: Tone.warn)),
                  if (leaves.isEmpty) Text('No pending requests.', style: TextStyle(color: c.text2)),
                  for (final l in leaves) _LeaveRow(leave: l, onDone: reload),
                ]))),
              ]),
          ]),
        );
      },
    );
  }
}

class _LeaveRow extends StatefulWidget {
  const _LeaveRow({required this.leave, required this.onDone});
  final Json leave;
  final Future<void> Function() onDone;
  @override
  State<_LeaveRow> createState() => _LeaveRowState();
}

class _LeaveRowState extends State<_LeaveRow> {
  bool _busy = false;
  Future<void> _decide(String status) async {
    setState(() => _busy = true);
    try {
      await context.api.post('/leaves/${widget.leave['id']}/decision', {'status': status});
      if (mounted) toast(context, status == 'APPROVED' ? 'Leave approved' : 'Leave rejected');
      await widget.onDone();
    } catch (e) {
      if (mounted) { toast(context, errText(e)); setState(() => _busy = false); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.leave; final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: Row(children: [
        AppAvatar(initials(l['teacherName'] as String)),
        const SizedBox(width: Space.md),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l['teacherName'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('${niceDate(l['from'] as String)} to ${niceDate(l['to'] as String)} - ${l['reason']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.text2, fontSize: 12)),
        ])),
        AppButton(label: 'Approve', height: 36, loading: _busy, onPressed: _busy ? null : () => _decide('APPROVED')),
        const SizedBox(width: 6),
        AppButton(label: 'Reject', height: 36, kind: BtnKind.secondary, onPressed: _busy ? null : () => _decide('REJECTED')),
      ]),
    );
  }
}
