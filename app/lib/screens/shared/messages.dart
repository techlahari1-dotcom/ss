import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../theme/tokens.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});
  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  Json? _sel;
  late Future<Json> _threads = context.api.get('/messages/threads');
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(const Duration(seconds: 12), (_) { if (mounted && _sel == null) _reloadThreads(); });
  }

  @override
  void dispose() { _poll?.cancel(); super.dispose(); }

  void _reloadThreads() => setState(() => _threads = context.api.get('/messages/threads'));

  Future<void> _new() async {
    final picked = await showDialog<Json>(context: context, builder: (_) => const _ContactPicker());
    if (picked != null) setState(() => _sel = picked);
  }

  Widget _list(BuildContext context) {
    final c = context.c;
    return FutureBuilder<Json>(
      future: _threads,
      builder: (context, snap) {
        if (snap.hasError && !snap.hasData) return ErrorState(message: errText(snap.error!), onRetry: _reloadThreads);
        if (!snap.hasData) return const SkeletonList(rows: 4);
        final list = snap.data!.list('threads');
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.all(Space.md), child: AppButton(label: 'New message', icon: Icons.edit_rounded, expand: true, onPressed: _new)),
          if (list.isEmpty) const Expanded(child: EmptyState(icon: Icons.chat_bubble_outline_rounded, title: 'No conversations yet', message: 'Start one with New message.'))
          else Expanded(child: ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, i) {
              final t = list[i]; final w = t['with'] as Json; final unread = (t['unread'] ?? 0) as int; final sel = _sel?['id'] == w['id'];
              return InkWell(
                onTap: () => setState(() => _sel = {'id': w['id'], 'name': w['name'], 'role': w['role']}),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.md),
                  color: sel ? c.brandTint : null,
                  child: Row(children: [
                    AppAvatar(initials((w['name'] ?? '?') as String)),
                    const SizedBox(width: Space.md),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((w['name'] ?? w['id']) as String, style: TextStyle(fontWeight: unread > 0 ? FontWeight.w800 : FontWeight.w600)),
                      Text((t['last'] as Json)['text'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.text2, fontSize: 13)),
                    ])),
                    if (unread > 0) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: c.brand, borderRadius: BorderRadius.circular(999)), child: Text('$unread', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700))),
                  ]),
                ),
              );
            },
          )),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (isWide(context)) {
      return Padding(
        padding: const EdgeInsets.all(Space.xxl),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: 340, child: AppCard(padding: EdgeInsets.zero, child: ClipRRect(borderRadius: BorderRadius.circular(Radii.lg), child: _list(context)))),
          const SizedBox(width: Space.lg),
          Expanded(child: AppCard(padding: EdgeInsets.zero, child: _sel == null
              ? const EmptyState(icon: Icons.forum_outlined, title: 'Pick a conversation', message: 'Choose someone from the left or start a new message.')
              : ThreadView(key: ValueKey(_sel!['id']), contact: _sel!, onSent: _reloadThreads))),
        ]),
      );
    }
    if (_sel != null) {
      return Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.sm),
          child: Row(children: [
            IconButton(tooltip: 'Back', onPressed: () { setState(() => _sel = null); _reloadThreads(); }, icon: const Icon(Icons.arrow_back_rounded)),
            AppAvatar(initials((_sel!['name'] ?? '?') as String), size: 32),
            const SizedBox(width: Space.md),
            Expanded(child: Text((_sel!['name'] ?? _sel!['id']) as String, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          ]),
        ),
        Divider(height: 1, color: c.border),
        Expanded(child: ThreadView(key: ValueKey(_sel!['id']), contact: _sel!, onSent: () {})),
      ]);
    }
    return _list(context);
  }
}

class ThreadView extends StatefulWidget {
  const ThreadView({super.key, required this.contact, required this.onSent});
  final Json contact;
  final VoidCallback onSent;
  @override
  State<ThreadView> createState() => _ThreadViewState();
}

class _ThreadViewState extends State<ThreadView> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  List<Json> _msgs = [];
  bool _loading = true, _sending = false;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 6), (_) => _load(quiet: true));
  }

  @override
  void dispose() { _poll?.cancel(); _text.dispose(); _scroll.dispose(); super.dispose(); }

  Future<void> _load({bool quiet = false}) async {
    try {
      final r = await context.api.get('/messages/thread/${Uri.encodeComponent(widget.contact['id'] as String)}');
      if (!mounted) return;
      final next = r.list('messages');
      final grew = next.length != _msgs.length;
      setState(() { _msgs = next; _loading = false; _error = null; });
      if (grew) WidgetsBinding.instance.addPostFrameCallback((_) { if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut); });
    } catch (e) {
      if (mounted && !quiet) setState(() { _error = errText(e); _loading = false; });
    }
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await context.api.post('/messages', {'to': widget.contact['id'], 'text': t});
      _text.clear();
      await _load();
      widget.onSent();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c; final me = context.session.userId;
    return Column(children: [
      if (isWide(context)) Container(
        padding: const EdgeInsets.all(Space.lg),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
        child: Row(children: [
          AppAvatar(initials((widget.contact['name'] ?? '?') as String)),
          const SizedBox(width: Space.md),
          Text((widget.contact['name'] ?? widget.contact['id']) as String, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(width: Space.sm),
          if (widget.contact['role'] != null) StatusBadge(roleLabel(widget.contact['role'] as String)),
        ]),
      ),
      Expanded(
        child: _loading ? const SkeletonList(rows: 3) : _error != null ? ErrorState(message: _error!, onRetry: _load) : _msgs.isEmpty
            ? const EmptyState(icon: Icons.waving_hand_rounded, title: 'Say hello', message: 'Write your first message below.')
            : ListView.builder(
                controller: _scroll, padding: const EdgeInsets.all(Space.lg), itemCount: _msgs.length,
                itemBuilder: (_, i) {
                  final m = _msgs[i]; final mine = m['from'] == me;
                  return FadeSlideIn(
                    dy: 8, durationMs: 250,
                    child: Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.7 > 460 ? 460 : MediaQuery.of(context).size.width * 0.7),
                        margin: const EdgeInsets.only(bottom: Space.sm), padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.md),
                        decoration: BoxDecoration(
                          color: mine ? c.brand : c.sunken,
                          borderRadius: BorderRadius.only(topLeft: const Radius.circular(16), topRight: const Radius.circular(16), bottomLeft: Radius.circular(mine ? 16 : 4), bottomRight: Radius.circular(mine ? 4 : 16)),
                        ),
                        child: Text(m['text'] as String, style: TextStyle(color: mine ? Colors.white : c.text1, height: 1.4)),
                      ),
                    ),
                  );
                },
              ),
      ),
      Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Row(children: [
          Expanded(child: TextField(controller: _text, minLines: 1, maxLines: 3, textInputAction: TextInputAction.send, onSubmitted: (_) => _send(), decoration: const InputDecoration(hintText: 'Type a message'))),
          const SizedBox(width: Space.sm),
          AppButton(label: 'Send', icon: Icons.send_rounded, loading: _sending, onPressed: _send, height: 48),
        ]),
      ),
    ]);
  }
}

class _ContactPicker extends StatefulWidget {
  const _ContactPicker();
  @override
  State<_ContactPicker> createState() => _ContactPickerState();
}

class _ContactPickerState extends State<_ContactPicker> {
  Timer? _deb;
  late Future<Json> _f = context.api.get('/contacts');
  @override
  void dispose() { _deb?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 560),
          child: Padding(
            padding: const EdgeInsets.all(Space.xl),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('New message', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: Space.md),
              TextField(
                decoration: const InputDecoration(hintText: 'Search by name or ID', prefixIcon: Icon(Icons.search_rounded)),
                onChanged: (v) { _deb?.cancel(); _deb = Timer(const Duration(milliseconds: 300), () { if (mounted) setState(() => _f = context.api.get('/contacts', query: v.trim().isEmpty ? null : {'q': v.trim()})); }); },
              ),
              const SizedBox(height: Space.md),
              Flexible(child: FutureBuilder<Json>(
                future: _f,
                builder: (context, snap) {
                  if (snap.hasError) return Text(errText(snap.error!));
                  if (!snap.hasData) return const Padding(padding: EdgeInsets.all(Space.xl), child: Center(child: CircularProgressIndicator()));
                  final list = snap.data!.list('contacts');
                  if (list.isEmpty) return const Padding(padding: EdgeInsets.all(Space.xl), child: Text('No one found.'));
                  return ListView.builder(shrinkWrap: true, itemCount: list.length, itemBuilder: (_, i) => ListTile(
                    leading: AppAvatar(initials(list[i]['name'] as String), size: 36),
                    title: Text(list[i]['name'] as String), subtitle: Text('${roleLabel(list[i]['role'] as String)} - ${list[i]['id']}'),
                    onTap: () => Navigator.pop(context, list[i]),
                  ));
                },
              )),
            ]),
          ),
        ),
      );
}
