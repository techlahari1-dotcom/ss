import 'package:flutter/material.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../theme/tokens.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';

String audienceLabel(String a) => a == 'ALL' ? 'Everyone' : a == 'TEACHERS' ? 'Teachers' : a == 'PARENTS' ? 'Parents' : a.replaceFirst('CLASS:', 'Class ');

class NoticesPage extends StatefulWidget {
  const NoticesPage({super.key});
  @override
  State<NoticesPage> createState() => _NoticesPageState();
}

class _NoticesPageState extends State<NoticesPage> {
  late Future<Json> _f = context.api.get('/notices');
  void _refresh() => setState(() => _f = context.api.get('/notices'));

  Future<void> _compose() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => const _ComposeNotice());
    if (ok == true) { _refresh(); if (mounted) toast(context, 'Notice sent'); }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final canPost = context.session.isAdmin;
    return PageBody(
      child: FutureBuilder<Json>(
        future: _f,
        builder: (context, snap) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (canPost) Padding(padding: const EdgeInsets.only(bottom: Space.lg), child: Align(alignment: Alignment.centerLeft, child: AppButton(label: 'New notice', icon: Icons.add_rounded, onPressed: _compose))),
            if (snap.hasError) ErrorState(message: errText(snap.error!), onRetry: _refresh)
            else if (!snap.hasData) const SkeletonList()
            else if (snap.data!.list('notices').isEmpty) const EmptyState(icon: Icons.campaign_outlined, title: 'No notices yet', message: 'New notices from the school will show up here.')
            else Column(children: [
              for (final (i, n) in snap.data!.list('notices').indexed) Padding(
                padding: const EdgeInsets.only(bottom: Space.md),
                child: FadeSlideIn(
                  delayMs: i < 10 ? i * 60 : 0,
                  child: AppCard(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(width: 44, height: 44, decoration: BoxDecoration(color: c.brandTint, borderRadius: BorderRadius.circular(Radii.md)), child: Icon(Icons.campaign_rounded, color: c.brandText)),
                    const SizedBox(width: Space.lg),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(n['title'] as String, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text(n['body'] as String, style: TextStyle(color: c.text2, height: 1.45)),
                      const SizedBox(height: Space.sm),
                      Text('${n['byName']} - ${DateTime.fromMillisecondsSinceEpoch(n['createdAt'] as int).toLocal().toString().substring(0, 10)}', style: TextStyle(color: c.text3, fontSize: 12)),
                    ])),
                    const SizedBox(width: Space.sm),
                    StatusBadge(audienceLabel(n['audience'] as String), tone: Tone.info),
                  ])),
                ),
              ),
            ]),
          ]);
        },
      ),
    );
  }
}

class _ComposeNotice extends StatefulWidget {
  const _ComposeNotice();
  @override
  State<_ComposeNotice> createState() => _ComposeNoticeState();
}

class _ComposeNoticeState extends State<_ComposeNotice> {
  final _title = TextEditingController(), _body = TextEditingController();
  List<String> _audiences = ['ALL', 'TEACHERS', 'PARENTS'];
  String _aud = 'ALL';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    context.api.get('/classes').then((r) { if (mounted) setState(() => _audiences = ['ALL', 'TEACHERS', 'PARENTS', ...r.list('classes').map((x) => 'CLASS:${x['name']}')]); }).catchError((_) {});
  }

  @override
  void dispose() { _title.dispose(); _body.dispose(); super.dispose(); }

  Future<void> _send() async {
    setState(() { _busy = true; _error = null; });
    try {
      await context.api.post('/notices', {'title': _title.text, 'body': _body.text, 'audience': _aud});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _error = errText(e); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('New notice'),
        content: SizedBox(width: 440, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          LabeledField('Title', _title),
          LabeledField('Message', _body, maxLines: 4),
          const FieldLabel('Send to'),
          DropdownButtonFormField<String>(value: _aud, isExpanded: true, items: [for (final a in _audiences) DropdownMenuItem(value: a, child: Text(audienceLabel(a)))], onChanged: (v) => setState(() => _aud = v ?? 'ALL')),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: Space.md), child: Text(_error!, style: TextStyle(color: context.c.badText, fontWeight: FontWeight.w600))),
        ]))),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          AppButton(label: 'Send notice', icon: Icons.send_rounded, loading: _busy, onPressed: _send),
        ],
      );
}
