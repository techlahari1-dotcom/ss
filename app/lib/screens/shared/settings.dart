import 'package:flutter/material.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../theme/tokens.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.session; final c = context.c;
    return PageBody(
      child: ListenableBuilder(
        listenable: s,
        builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ResponsiveWrap(minWidth: 380, children: [
            FadeSlideIn(child: AppCard(child: Row(children: [
              AppAvatar(initials(s.name), size: 64, bg: c.sun, fg: const Color(0xFF0B1220)),
              const SizedBox(width: Space.lg),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                Text('${roleLabel(s.role)} - ${s.userId}', style: TextStyle(color: c.text2)),
              ])),
            ]))),
            FadeSlideIn(delayMs: 80, child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionTitle('Appearance'),
              Row(children: [
                for (final m in ThemeMode.values) Expanded(child: Padding(
                  padding: const EdgeInsets.only(right: Space.sm),
                  child: PressScale(
                    onTap: () => s.setTheme(m),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200), padding: const EdgeInsets.all(Space.md),
                      decoration: BoxDecoration(color: s.themeMode == m ? c.brandTint : c.surface, borderRadius: BorderRadius.circular(Radii.md), border: Border.all(color: s.themeMode == m ? c.brand : c.border, width: 2)),
                      child: Column(children: [
                        Icon(m == ThemeMode.light ? Icons.light_mode_rounded : m == ThemeMode.dark ? Icons.dark_mode_rounded : Icons.brightness_auto_rounded, color: s.themeMode == m ? c.brandText : c.text2),
                        const SizedBox(height: 6),
                        Text(m == ThemeMode.system ? 'Auto' : m == ThemeMode.light ? 'Light' : 'Dark', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      ]),
                    ),
                  ),
                )),
              ]),
            ]))),
          ]),
          const SizedBox(height: Space.lg),
          ResponsiveWrap(minWidth: 380, children: [
            const FadeSlideIn(delayMs: 140, child: _PasswordCard()),
            FadeSlideIn(delayMs: 200, child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionTitle('Session'),
              Text('Sign out of this device.', style: TextStyle(color: c.text2)),
              const SizedBox(height: Space.lg),
              AppButton(label: 'Sign out', icon: Icons.logout_rounded, kind: BtnKind.secondary, onPressed: () => s.logout()),
            ]))),
          ]),
        ]),
      ),
    );
  }
}

class _PasswordCard extends StatefulWidget {
  const _PasswordCard();
  @override
  State<_PasswordCard> createState() => _PasswordCardState();
}

class _PasswordCardState extends State<_PasswordCard> {
  final _old = TextEditingController(), _new = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() { _old.dispose(); _new.dispose(); super.dispose(); }

  Future<void> _save() async {
    setState(() { _busy = true; _error = null; });
    try {
      await context.api.post('/auth/change-password', {'oldPassword': _old.text, 'newPassword': _new.text});
      _old.clear(); _new.clear();
      if (mounted) toast(context, 'Password changed');
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionTitle('Change password'),
          LabeledField('Current password', _old, obscure: true),
          LabeledField('New password', _new, obscure: true, hint: '8+ characters with a letter and a number'),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: Space.md), child: Text(_error!, style: TextStyle(color: context.c.badText, fontWeight: FontWeight.w600))),
          const SizedBox(height: Space.lg),
          AppButton(label: 'Update password', loading: _busy, onPressed: _save),
        ]),
      );
}
