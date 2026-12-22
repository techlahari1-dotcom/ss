import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'format.dart';

const kAudience = String.fromEnvironment('AUDIENCE', defaultValue: 'all');

class Session extends ChangeNotifier {
  Session({required this.api, this.prefs, this.audience = kAudience}) {
    api.onUnauthorized = () { logout(); };
  }

  final ApiClient api;
  final SharedPreferences? prefs;
  final String audience;
  Json? user;
  ThemeMode themeMode = ThemeMode.system;
  bool ready = false;

  bool get loggedIn => user != null;
  String get role => (user?['role'] ?? '') as String;
  String get name => (user?['name'] ?? '') as String;
  String get userId => (user?['id'] ?? '') as String;
  String? get studentId => user?['studentId'] as String?;
  bool get isAdmin => role == 'PRINCIPAL' || role == 'OFFICE';

  Future<void> restore() async {
    final p = prefs;
    if (p != null) {
      final t = p.getString('token'); final u = p.getString('user'); final m = p.getString('theme');
      if (m != null) themeMode = ThemeMode.values.firstWhere((e) => e.name == m, orElse: () => ThemeMode.system);
      if (t != null && u != null) {
        try {
          final saved = jsonDecode(u) as Json;
          if (roleAllowed(saved['role'] as String, audience)) { api.token = t; user = saved; }
        } catch (_) {}
      }
    }
    ready = true;
    notifyListeners();
  }

  /// Signs in. [expectedRole] is what the person picked on the login screen.
  Future<void> login(String id, String password, {String? expectedRole}) async {
    final res = await api.post('/auth/login', {'userId': id.trim(), 'password': password});
    final u = res['user'] as Json;
    final role = u['role'] as String;
    if (!roleAllowed(role, audience)) {
      throw ApiException(403, audience == 'admin'
          ? 'Teachers and parents please use the mobile app.'
          : 'Principal and office please use the web portal.');
    }
    if (expectedRole != null && expectedRole != role) {
      throw ApiException(403, 'This is a ${roleLabel(role)} account. Please choose ${roleLabel(role)} above.');
    }
    api.token = res['token'] as String;
    user = u;
    await prefs?.setString('token', api.token!);
    await prefs?.setString('user', jsonEncode(u));
    notifyListeners();
  }

  Future<void> logout() async {
    api.token = null; user = null;
    await prefs?.remove('token'); await prefs?.remove('user');
    notifyListeners();
  }

  Future<void> setTheme(ThemeMode m) async {
    themeMode = m;
    await prefs?.setString('theme', m.name);
    notifyListeners();
  }
}

class SessionScope extends InheritedNotifier<Session> {
  const SessionScope({super.key, required Session session, required super.child}) : super(notifier: session);
  static Session of(BuildContext context) => context.getInheritedWidgetOfExactType<SessionScope>()!.notifier!;
}

extension SessionContext on BuildContext {
  Session get session => SessionScope.of(this);
  ApiClient get api => SessionScope.of(this).api;
}
