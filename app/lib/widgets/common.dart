import 'package:flutter/material.dart';
import '../core/api.dart';
import '../theme/tokens.dart';
import 'anim.dart';

String errText(Object e) => e is ApiException ? e.message : 'Something went wrong. Please try again.';

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(message)));
}

bool isWide(BuildContext context) => MediaQuery.of(context).size.width >= 960;

// ---------- cards ----------
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(Space.xl), this.onTap, this.color});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface, borderRadius: BorderRadius.circular(Radii.lg), border: Border.all(color: c.border),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: child,
    );
    return onTap == null ? box : PressScale(onTap: onTap, child: box);
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: Space.md),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          if (trailing != null) trailing!,
        ]),
      );
}

// ---------- badge ----------
enum Tone { ok, bad, warn, info, neutral }

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.text, {super.key, this.tone = Tone.neutral});
  final String text;
  final Tone tone;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = switch (tone) {
      Tone.ok => (c.okTint, c.okText),
      Tone.bad => (c.badTint, c.badText),
      Tone.warn => (c.sunTint, c.sunText),
      Tone.info => (c.infoTint, c.infoText),
      Tone.neutral => (c.sunken, c.text2),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

Tone feeTone(String status) => switch (status) { 'PAID' => Tone.ok, 'DUE' => Tone.bad, 'UPCOMING' => Tone.info, _ => Tone.neutral };

// ---------- buttons ----------
enum BtnKind { primary, secondary, ghost, danger }

class AppButton extends StatelessWidget {
  const AppButton({super.key, required this.label, this.onPressed, this.icon, this.kind = BtnKind.primary, this.loading = false, this.expand = false, this.height = 44});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final BtnKind kind;
  final bool loading, expand;
  final double height;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final enabled = onPressed != null && !loading;
    final (bg, fg, border) = switch (kind) {
      BtnKind.primary => (c.brand, Colors.white, c.brand),
      BtnKind.secondary => (c.surface, c.text1, c.border2),
      BtnKind.ghost => (Colors.transparent, c.brandText, Colors.transparent),
      BtnKind.danger => (c.bad, c.onBad, c.bad),
    };
    return Semantics(
      button: true, enabled: enabled, label: label,
      child: ExcludeSemantics(
        child: Opacity(
          opacity: enabled || loading ? 1 : 0.5,
          child: PressScale(
            onTap: enabled ? onPressed : null,
            child: Container(
              height: height,
              constraints: const BoxConstraints(minWidth: 44),
              padding: const EdgeInsets.symmetric(horizontal: Space.lg),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(Radii.md), border: Border.all(color: border)),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (loading) SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
                  else if (icon != null) Icon(icon, size: 18, color: fg),
                  if (loading || icon != null) const SizedBox(width: 8),
                  Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 14))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppAvatar extends StatelessWidget {
  const AppAvatar(this.text, {super.key, this.size = 40, this.bg, this.fg});
  final String text;
  final double size;
  final Color? bg, fg;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: size, height: size, alignment: Alignment.center,
      decoration: BoxDecoration(color: bg ?? c.brandTint, shape: BoxShape.circle),
      child: Text(text, style: TextStyle(color: fg ?? c.brandText, fontWeight: FontWeight.w700, fontSize: size * 0.34)),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.icon, required this.label, required this.value, this.format, this.tone = Tone.info, this.badge, this.delayMs = 0});
  final IconData icon;
  final String label;
  final num value;
  final String Function(num)? format;
  final Tone tone;
  final Widget? badge;
  final int delayMs;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = switch (tone) {
      Tone.ok => (c.okTint, c.okText), Tone.bad => (c.badTint, c.badText), Tone.warn => (c.sunTint, c.sunText),
      _ => (c.brandTint, c.brandText),
    };
    return FadeSlideIn(
      delayMs: delayMs,
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Container(width: 44, height: 44, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(Radii.md)), child: Icon(icon, color: fg)),
            if (badge != null) badge!,
          ]),
          const SizedBox(height: Space.lg),
          CountUp(value: value, format: format, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: c.text2, fontSize: 13, fontWeight: FontWeight.w500)),
        ]),
      ),
    );
  }
}

// ---------- states ----------
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Space.x3),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 64, height: 64, decoration: BoxDecoration(color: c.brandTint, shape: BoxShape.circle), child: Icon(icon, color: c.brandText, size: 30)),
          const SizedBox(height: Space.lg),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          if (message != null) ...[const SizedBox(height: 4), Text(message!, textAlign: TextAlign.center, style: TextStyle(color: c.text2))],
          if (action != null) ...[const SizedBox(height: Space.lg), action!],
        ]),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.cloud_off_rounded, title: 'Could not load this', message: message,
        action: onRetry == null ? null : AppButton(label: 'Try again', icon: Icons.refresh_rounded, kind: BtnKind.secondary, onPressed: onRetry),
      );
}

class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.rows = 5});
  final int rows;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(children: [
          for (var i = 0; i < rows; i++) const Padding(padding: EdgeInsets.only(bottom: Space.md), child: Skeleton(height: 64, radius: 16)),
        ]),
      );
}

/// Loads data, shows skeleton / error / content, and hands the builder a reload callback.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  late Future<T> _f = widget.load();

  Future<void> reload() async {
    final f = widget.load();
    setState(() => _f = f);
    try { await f; } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _f,
        builder: (context, snap) {
          if (snap.hasError) return ErrorState(message: errText(snap.error!), onRetry: reload);
          if (snap.connectionState != ConnectionState.done) return const SkeletonList();
          return widget.builder(context, snap.data as T, reload);
        },
      );
}

// ---------- dialogs and form bits ----------
Future<bool> confirm(BuildContext context, String title, String message, {String confirmLabel = 'Confirm', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title), content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirmLabel)),
      ],
    ),
  );
  return r ?? false;
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6, top: Space.md),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.c.text2)),
      );
}

/// Scrollable row of selectable chips.
class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.items, required this.selected, required this.onSelect});
  final List<String> items;
  final String selected;
  final ValueChanged<String> onSelect;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final it in items)
          Padding(
            padding: const EdgeInsets.only(right: Space.sm),
            child: PressScale(
              onTap: () => onSelect(it),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: it == selected ? c.brandTint : c.surface, borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: it == selected ? c.brand : c.border2),
                ),
                child: Text(it, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: it == selected ? c.brandText : c.text1)),
              ),
            ),
          ),
      ]),
    );
  }
}

class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsets? padding;
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: SingleChildScrollView(
            padding: padding ?? EdgeInsets.all(isWide(context) ? Space.xxl : Space.lg),
            child: child,
          ),
        ),
      );
}

/// Lays children out in as many equal columns as fit [minWidth].
class ResponsiveWrap extends StatelessWidget {
  const ResponsiveWrap({super.key, required this.children, this.minWidth = 260, this.gap = Space.lg});
  final List<Widget> children;
  final double minWidth, gap;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth.isFinite ? box.maxWidth : minWidth;
        final n = ((w + gap) / (minWidth + gap)).floor().clamp(1, children.isEmpty ? 1 : children.length);
        final itemW = (w - gap * (n - 1)) / n;
        return Wrap(spacing: gap, runSpacing: gap, children: [for (final c in children) SizedBox(width: itemW, child: c)]);
      });
}

class ClassDropdown extends StatelessWidget {
  const ClassDropdown({super.key, required this.classes, required this.value, required this.onChanged, this.allLabel});
  final List<String> classes;
  final String value;
  final ValueChanged<String> onChanged;
  final String? allLabel;
  @override
  Widget build(BuildContext context) {
    final items = [if (allLabel != null) DropdownMenuItem(value: '', child: Text(allLabel!)), for (final c in classes) DropdownMenuItem(value: c, child: Text('Class $c'))];
    final safe = items.any((i) => i.value == value) ? value : (items.isEmpty ? null : items.first.value);
    return SizedBox(
      width: 170,
      child: DropdownButtonFormField<String>(
        value: safe, items: items, isExpanded: true,
        decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
        onChanged: (v) { if (v != null) onChanged(v); },
      ),
    );
  }
}

/// Simple labelled text field used inside dialogs.
class LabeledField extends StatelessWidget {
  const LabeledField(this.label, this.controller, {super.key, this.keyboard, this.maxLines = 1, this.obscure = false, this.hint, this.maxLength});
  final String label;
  final TextEditingController controller;
  final TextInputType? keyboard;
  final int maxLines;
  final bool obscure;
  final String? hint;
  final int? maxLength;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FieldLabel(label),
        TextField(controller: controller, keyboardType: keyboard, maxLines: maxLines, obscureText: obscure, maxLength: maxLength, decoration: InputDecoration(hintText: hint, counterText: '')),
      ]);
}
