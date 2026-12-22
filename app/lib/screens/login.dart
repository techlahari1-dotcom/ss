import 'package:flutter/material.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../theme/tokens.dart';
import '../widgets/anim.dart';
import '../widgets/common.dart';
import '../widgets/shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final _id = TextEditingController();
  final _pw = TextEditingController();
  late final AnimationController _blob = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat(reverse: true);
  String _role = 'PRINCIPAL';
  bool _busy = false, _show = false;
  String? _error;

  List<String> get _roles {
    final a = context.session.audience;
    return a == 'admin' ? ['PRINCIPAL', 'OFFICE'] : a == 'mobile' ? ['TEACHER', 'PARENT'] : ['PRINCIPAL', 'OFFICE', 'TEACHER', 'PARENT'];
  }

  String get _idLabel => _role == 'PARENT' ? 'Admission number' : 'User ID';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) setState(() => _role = _roles.first); });
  }

  @override
  void dispose() { _id.dispose(); _pw.dispose(); _blob.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (_id.text.trim().isEmpty || _pw.text.isEmpty) { setState(() => _error = 'Please enter your $_idLabel and password.'); return; }
    setState(() { _busy = true; _error = null; });
    try {
      await context.session.login(_id.text, _pw.text, expectedRole: _role);
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final wide = isWide(context);
    final form = _form(c);
    return Scaffold(
      body: wide
          ? Row(children: [Expanded(child: _brandPanel(c)), Expanded(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(Space.x3), child: form)))])
          : SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(Space.xl), child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(width: 44, height: 44, decoration: BoxDecoration(color: c.brand, borderRadius: BorderRadius.circular(Radii.md)), child: const Icon(Icons.school_rounded, color: Colors.white)),
                const SizedBox(width: Space.md),
                const Text('Sunrise Public School', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
              ]),
              const SizedBox(height: Space.x3),
              form,
            ])))),
    );
  }

  Widget _brandPanel(AppColors c) => Container(
        color: c.brand, padding: const EdgeInsets.all(64), clipBehavior: Clip.hardEdge,
        child: Stack(children: [
          AnimatedBuilder(animation: _blob, builder: (_, __) => Positioned(right: -120, top: -120 + _blob.value * 24, child: Container(width: 420, height: 420, decoration: BoxDecoration(color: c.sun, shape: BoxShape.circle)))),
          AnimatedBuilder(animation: _blob, builder: (_, __) => Positioned(left: -180, bottom: -200 - _blob.value * 20, child: Container(width: 520, height: 520, decoration: const BoxDecoration(color: Colors.white12, shape: BoxShape.circle)))),
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Row(children: [
              Icon(Icons.school_rounded, color: Colors.white, size: 36), SizedBox(width: Space.md),
              Text('Sunrise Public School', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 20)),
            ]),
            FadeSlideIn(dy: 24, durationMs: 700, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Poore school ka hisaab,\nek hi jagah.', style: TextStyle(color: Colors.white, fontSize: 48, height: 1.1, fontWeight: FontWeight.w800, letterSpacing: -1)),
              const SizedBox(height: Space.lg),
              const Text('Attendance, fees, marks, notices aur chat.', style: TextStyle(color: Colors.white, fontSize: 18)),
            ])),
            const Text('Session 2026-27', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ]),
        ]),
      );

  Widget _form(AppColors c) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: FadeSlideIn(
          child: AutofillGroup(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Welcome back', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
              const SizedBox(height: 4),
              Text('Sign in with your school account.', style: TextStyle(color: c.text2)),
              const SizedBox(height: Space.xl),
              if (_roles.length > 1)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: c.sunken, borderRadius: BorderRadius.circular(Radii.md)),
                  child: Row(children: [
                    for (final r in _roles)
                      Expanded(
                        child: Semantics(
                          button: true, selected: r == _role, label: roleLabel(r),
                          child: PressScale(
                            onTap: () => setState(() { _role = r; _error = null; }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200), height: 40, alignment: Alignment.center,
                              decoration: BoxDecoration(color: r == _role ? c.surface : Colors.transparent, borderRadius: BorderRadius.circular(Radii.sm)),
                              child: Text(roleLabel(r), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: r == _role ? c.brandText : c.text2)),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              FieldLabel(_idLabel),
              TextField(controller: _id, autofillHints: const [AutofillHints.username], textInputAction: TextInputAction.next, decoration: const InputDecoration()),
              const FieldLabel('Password'),
              TextField(
                controller: _pw, obscureText: !_show, autofillHints: const [AutofillHints.password], onSubmitted: (_) => _submit(),
                decoration: InputDecoration(suffixIcon: IconButton(tooltip: _show ? 'Hide password' : 'Show password', icon: Icon(_show ? Icons.visibility_off_rounded : Icons.visibility_rounded), onPressed: () => setState(() => _show = !_show))),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                child: _error == null ? const SizedBox(height: Space.xl) : Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.md),
                  child: Container(
                    padding: const EdgeInsets.all(Space.md),
                    decoration: BoxDecoration(color: c.badTint, borderRadius: BorderRadius.circular(Radii.md)),
                    child: Row(children: [Icon(Icons.error_outline_rounded, color: c.badText, size: 18), const SizedBox(width: 8), Expanded(child: Text(_error!, style: TextStyle(color: c.badText, fontSize: 13, fontWeight: FontWeight.w600)))]),
                  ),
                ),
              ),
              AppButton(label: 'Sign in', expand: true, height: 48, loading: _busy, onPressed: _submit),
              const SizedBox(height: Space.lg),
              Center(child: Text('Forgot your password? Please ask the school office to reset it.', textAlign: TextAlign.center, style: TextStyle(color: c.text3, fontSize: 12))),
              const SizedBox(height: Space.lg),
              const Align(child: ThemeToggle()),
            ]),
          ),
        ),
      );
}
