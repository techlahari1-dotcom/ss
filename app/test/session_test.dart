import 'package:flutter/material.dart' show ThemeMode;
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunrise_school/core/api.dart';
import 'package:sunrise_school/core/session.dart';

http.Response json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

Future<Session> make(String role, {String audience = 'all'}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(baseUrl: 'http://api.test', client: MockClient((r) async {
    if (r.url.path == '/auth/login') {
      return json({'ok': true, 'token': 'tok', 'user': {'id': 'u1', 'name': 'Test User', 'role': role, 'studentId': role == 'PARENT' ? 's1' : null}});
    }
    return json({'ok': true});
  }));
  return Session(api: api, prefs: prefs, audience: audience);
}

void main() {
  test('login stores user and token and notifies', () async {
    final s = await make('TEACHER');
    var notified = 0; s.addListener(() => notified++);
    await s.login('u1', 'pw', expectedRole: 'TEACHER');
    expect(s.loggedIn, isTrue);
    expect(s.role, 'TEACHER');
    expect(s.api.token, 'tok');
    expect(notified, greaterThan(0));
  });

  test('wrong tab selected is rejected with a helpful message', () async {
    final s = await make('PARENT');
    await expectLater(s.login('u1', 'pw', expectedRole: 'TEACHER'), throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('Parent'))));
    expect(s.loggedIn, isFalse);
    expect(s.api.token, isNull);
  });

  test('admin web build refuses teachers', () async {
    final s = await make('TEACHER', audience: 'admin');
    await expectLater(s.login('u1', 'pw'), throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('mobile app'))));
    expect(s.loggedIn, isFalse);
  });

  test('mobile build refuses principal', () async {
    final s = await make('PRINCIPAL', audience: 'mobile');
    await expectLater(s.login('u1', 'pw'), throwsA(isA<ApiException>()));
    expect(s.loggedIn, isFalse);
  });

  test('logout clears everything including saved data', () async {
    final s = await make('OFFICE');
    await s.login('u1', 'pw');
    await s.logout();
    expect(s.loggedIn, isFalse);
    expect(s.api.token, isNull);
    expect(s.prefs!.getString('token'), isNull);
  });

  test('restore brings back a saved session and theme', () async {
    SharedPreferences.setMockInitialValues({'token': 'saved', 'user': jsonEncode({'id': 'p', 'name': 'P', 'role': 'PRINCIPAL'}), 'theme': 'dark'});
    final prefs = await SharedPreferences.getInstance();
    final s = Session(api: ApiClient(baseUrl: 'http://x', client: MockClient((r) async => json({}))), prefs: prefs, audience: 'all');
    await s.restore();
    expect(s.loggedIn, isTrue);
    expect(s.api.token, 'saved');
    expect(s.themeMode, ThemeMode.dark);
    expect(s.ready, isTrue);
  });

  test('restore ignores a saved role that this build may not use', () async {
    SharedPreferences.setMockInitialValues({'token': 'saved', 'user': jsonEncode({'id': 'p', 'name': 'P', 'role': 'PRINCIPAL'})});
    final prefs = await SharedPreferences.getInstance();
    final s = Session(api: ApiClient(baseUrl: 'http://x', client: MockClient((r) async => json({}))), prefs: prefs, audience: 'mobile');
    await s.restore();
    expect(s.loggedIn, isFalse);
  });

  test('a 401 from the API signs the user out', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var first = true;
    final api = ApiClient(baseUrl: 'http://api.test', client: MockClient((r) async {
      if (r.url.path == '/auth/login') return json({'ok': true, 'token': 't', 'user': {'id': 'u', 'name': 'U', 'role': 'OFFICE'}});
      first = false;
      return json({'ok': false, 'error': 'Please sign in again'}, 401);
    }));
    final s = Session(api: api, prefs: prefs, audience: 'all');
    await s.login('u', 'pw');
    await expectLater(api.get('/me'), throwsA(isA<ApiException>()));
    await Future<void>.delayed(Duration.zero);
    expect(first, isFalse);
    expect(s.loggedIn, isFalse);
  });
}
