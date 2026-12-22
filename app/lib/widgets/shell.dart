import 'package:flutter/material.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../theme/tokens.dart';
import 'anim.dart';
import 'common.dart';

class NavItem {
  const NavItem(this.icon, this.label, this.builder);
  final IconData icon;
  final String label;
  final WidgetBuilder builder;
}

class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key, this.onDark = false});
  final bool onDark;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final c = context.c;
    return Tooltip(
      message: dark ? 'Switch to light theme' : 'Switch to dark theme',
      child: PressScale(
        onTap: () => context.session.setTheme(dark ? ThemeMode.light : ThemeMode.dark),
        child: Container(
          width: 44, height: 44,
          decoration: BoxDecoration(color: onDark ? Colors.white12 : c.surface, shape: BoxShape.circle, border: Border.all(color: onDark ? Colors.white24 : c.border)),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (w, a) => RotationTransition(turns: Tween(begin: 0.75, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: w)),
            child: Icon(dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded, key: ValueKey(dark), color: onDark ? Colors.white : c.text1, size: 20),
          ),
        ),
      ),
    );
  }
}

Widget _switcher(int index, Widget child) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      transitionBuilder: (w, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(a), child: w)),
      child: KeyedSubtree(key: ValueKey(index), child: child),
    );

// ================= Admin (Principal / Office): sidebar on wide screens =================
class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.items});
  final List<NavItem> items;
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _i = 0;
  final _key = GlobalKey<ScaffoldState>();

  void _go(int i) { setState(() => _i = i); if (_key.currentState?.isDrawerOpen ?? false) Navigator.pop(context); }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final c = context.c;
    final s = context.session;
    final item = widget.items[_i];
    final sidebar = _Sidebar(items: widget.items, index: _i, onSelect: _go);
    return Scaffold(
      key: _key,
      drawer: wide ? null : Drawer(backgroundColor: c.nav, child: sidebar),
      body: Row(children: [
        if (wide) SizedBox(width: 248, child: sidebar),
        Expanded(
          child: Column(children: [
            Container(
              height: 72, padding: const EdgeInsets.symmetric(horizontal: Space.xl),
              decoration: BoxDecoration(color: c.surface, border: Border(bottom: BorderSide(color: c.border))),
              child: Row(children: [
                if (!wide) IconButton(tooltip: 'Open menu', onPressed: () => _key.currentState?.openDrawer(), icon: const Icon(Icons.menu_rounded)),
                Expanded(child: Text(item.label, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.3))),
                const ThemeToggle(),
                const SizedBox(width: Space.md),
                AppAvatar(initials(s.name), size: 40),
              ]),
            ),
            Expanded(child: _switcher(_i, item.builder(context))),
          ]),
        ),
      ]),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.items, required this.index, required this.onSelect});
  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = context.session;
    return Container(
      color: c.nav,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 40, height: 40, decoration: BoxDecoration(color: c.brand, borderRadius: BorderRadius.circular(Radii.md)), child: const Icon(Icons.school_rounded, color: Colors.white)),
              const SizedBox(width: Space.md),
              const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Sunrise', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                Text('PUBLIC SCHOOL', style: TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w600)),
              ]),
            ]),
            const SizedBox(height: Space.xxl),
            Expanded(
              child: ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final on = i == index;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: PressScale(
                      onTap: () => onSelect(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 44, padding: const EdgeInsets.symmetric(horizontal: Space.md),
                        decoration: BoxDecoration(color: on ? c.brand : Colors.transparent, borderRadius: BorderRadius.circular(Radii.md)),
                        child: Row(children: [
                          Icon(items[i].icon, size: 20, color: on ? Colors.white : Colors.white70),
                          const SizedBox(width: Space.md),
                          Text(items[i].label, style: TextStyle(color: on ? Colors.white : Colors.white70, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.all(Space.md),
              decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(Radii.md)),
              child: Row(children: [
                AppAvatar(initials(s.name), size: 36, bg: c.sun, fg: const Color(0xFF0B1220)),
                const SizedBox(width: Space.md),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                  Text(roleLabel(s.role), style: const TextStyle(color: Colors.white54, fontSize: 12)),
                ])),
                IconButton(tooltip: 'Sign out', onPressed: () => s.logout(), icon: const Icon(Icons.logout_rounded, color: Colors.white70, size: 20)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ================= Mobile (Teacher / Parent): bottom navigation =================
class MobileShell extends StatefulWidget {
  const MobileShell({super.key, required this.items});
  final List<NavItem> items;
  @override
  State<MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<MobileShell> {
  int _i = 0;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = context.session;
    final item = widget.items[_i];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.xl, Space.lg, Space.xl, Space.sm),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_i == 0 ? greeting() : roleLabel(s.role), style: TextStyle(color: c.text2, fontSize: 13, fontWeight: FontWeight.w500)),
                Text(_i == 0 ? s.name : item.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
              ])),
              const ThemeToggle(),
              const SizedBox(width: Space.sm),
              PopupMenuButton<String>(
                tooltip: 'Account',
                onSelected: (v) { if (v == 'out') s.logout(); },
                itemBuilder: (_) => const [PopupMenuItem(value: 'out', child: Text('Sign out'))],
                child: AppAvatar(initials(s.name), size: 44),
              ),
            ]),
          ),
          Expanded(child: _switcher(_i, item.builder(context))),
        ]),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.border))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(children: [
              for (var i = 0; i < widget.items.length; i++)
                Expanded(
                  child: Semantics(
                    button: true, selected: i == _i, label: widget.items[i].label,
                    child: PressScale(
                      onTap: () => setState(() => _i = i),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220), width: 52, height: 30,
                          decoration: BoxDecoration(color: i == _i ? c.brandTint : Colors.transparent, borderRadius: BorderRadius.circular(999)),
                          child: Icon(widget.items[i].icon, size: 22, color: i == _i ? c.brandText : c.text3),
                        ),
                        const SizedBox(height: 2),
                        Text(widget.items[i].label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: i == _i ? c.brandText : c.text3)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
