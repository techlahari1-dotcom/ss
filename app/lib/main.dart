import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/api.dart';
import 'core/session.dart';
import 'screens/home_router.dart';
import 'screens/login.dart';
import 'theme/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final session = Session(api: ApiClient(), prefs: prefs);
  await session.restore();
  runApp(SchoolApp(session: session));
}

class SchoolApp extends StatelessWidget {
  const SchoolApp({super.key, required this.session, this.fonts = true});
  final Session session;
  final bool fonts;

  @override
  Widget build(BuildContext context) {
    return SessionScope(
      session: session,
      child: ListenableBuilder(
        listenable: session,
        builder: (context, _) => MaterialApp(
          title: 'Sunrise School',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(fonts: fonts),
          darkTheme: AppTheme.dark(fonts: fonts),
          themeMode: session.themeMode,
          themeAnimationDuration: const Duration(milliseconds: 350),
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: session.loggedIn ? HomeRouter(key: ValueKey(session.userId)) : const LoginScreen(key: ValueKey('login')),
          ),
        ),
      ),
    );
  }
}
