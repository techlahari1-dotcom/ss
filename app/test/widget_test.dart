import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunrise_school/core/api.dart';
import 'package:sunrise_school/core/session.dart';
import 'package:sunrise_school/main.dart';
import 'package:sunrise_school/theme/theme.dart';
import 'package:sunrise_school/widgets/anim.dart';
import 'package:sunrise_school/widgets/common.dart';

http.Response json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

Future<Session> session({String role = 'PRINCIPAL'}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(baseUrl: 'http://api.test', client: MockClient((r) async {
    switch (r.url.path) {
      case '/auth/login':
        final b = jsonDecode(r.body) as Map<String, dynamic>;
        if (b['password'] != 'Good1234') return json({'ok': false, 'error': 'User ID or password is wrong'}, 401);
        return json({'ok': true, 'token': 't', 'user': {'id': 'principal', 'name': 'Dr. R. Sharma', 'role': role}});
      case '/dashboard':
        return json({'ok': true, 'students': 200, 'teachers': 20, 'notices': 2,
          'attendanceToday': {'present': 180, 'absent': 10, 'percent': 94.7, 'recordedClasses': 19, 'totalClasses': 20},
          'fees': {'collected': 426000, 'due': 182000, 'upcoming': 40000}});
      case '/notices':
        return json({'ok': true, 'notices': [{'id': 'n1', 'title': 'Annual Day rehearsal', 'body': 'x', 'audience': 'ALL', 'createdAt': 0, 'byName': 'P'}]});
      case '/leaves':
        return json({'ok': true, 'leaves': []});
      default:
        return json({'ok': true});
    }
  }));
  final s = Session(api: api, prefs: prefs, audience: 'all');
  await s.restore();
  return s;
}

Widget wrap(Widget child) => MaterialApp(theme: AppTheme.light(fonts: false), home: Scaffold(body: child));

void main() {
  testWidgets('app starts on the login screen with no demo credentials shown', (t) async {
    final s = await session();
    await t.pumpWidget(SchoolApp(session: s, fonts: false));
    await t.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.textContaining('password123'), findsNothing);
    expect(find.textContaining('Demo'), findsNothing);
  });

  testWidgets('empty form shows a friendly message and does not call the server', (t) async {
    final s = await session();
    await t.pumpWidget(SchoolApp(session: s, fonts: false));
    await t.pumpAndSettle();
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle();
    expect(find.textContaining('Please enter'), findsOneWidget);
    expect(s.loggedIn, isFalse);
  });

  testWidgets('wrong password shows the server message', (t) async {
    final s = await session();
    await t.pumpWidget(SchoolApp(session: s, fonts: false));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'principal');
    await t.enterText(find.byType(TextField).at(1), 'nope');
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle();
    expect(find.text('User ID or password is wrong'), findsOneWidget);
  });

  testWidgets('principal signs in and lands on the overview with live numbers', (t) async {
    final s = await session();
    await t.pumpWidget(SchoolApp(session: s, fonts: false));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'principal');
    await t.enterText(find.byType(TextField).at(1), 'Good1234');
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 10));
    expect(s.loggedIn, isTrue);
    expect(find.text('Overview'), findsWidgets);
    expect(find.text('200'), findsOneWidget);
    expect(find.text('Annual Day rehearsal'), findsOneWidget);
  });

  testWidgets('theme toggle switches between light and dark', (t) async {
    final s = await session();
    await t.pumpWidget(SchoolApp(session: s, fonts: false));
    await t.pumpAndSettle();
    final before = Theme.of(t.element(find.text('Welcome back'))).brightness;
    await t.tap(find.byTooltip('Switch to dark theme'));
    await t.pumpAndSettle();
    final after = Theme.of(t.element(find.text('Welcome back'))).brightness;
    expect(before, Brightness.light);
    expect(after, Brightness.dark);
  });

  group('building blocks', () {
    testWidgets('CountUp ends on the final value', (t) async {
      await t.pumpWidget(wrap(const CountUp(value: 1234, format: _fmt)));
      await t.pumpAndSettle();
      expect(find.text('n=1234'), findsOneWidget);
    });

    testWidgets('CountUp skips animation when motion is reduced', (t) async {
      await t.pumpWidget(MediaQuery(data: const MediaQueryData(disableAnimations: true), child: wrap(const CountUp(value: 50, format: _fmt))));
      expect(find.text('n=50'), findsOneWidget);
    });

    testWidgets('AppButton fires onPressed, and is inert when disabled or loading', (t) async {
      var n = 0;
      await t.pumpWidget(wrap(Column(children: [
        AppButton(label: 'Go', onPressed: () => n++),
        const AppButton(label: 'Off'),
        AppButton(label: 'Busy', loading: true, onPressed: () => n += 10),
      ])));
      await t.tap(find.text('Go'));
      await t.tap(find.text('Off'));
      await t.tap(find.text('Busy'));
      await t.pump();
      expect(n, 1);
    });

    testWidgets('Loader shows content, then error with retry', (t) async {
      var calls = 0;
      await t.pumpWidget(wrap(Loader<String>(
        load: () async { calls++; if (calls == 1) throw ApiException(500, 'Server is down'); return 'loaded'; },
        builder: (_, d, __) => Text(d),
      )));
      await t.pumpAndSettle();
      expect(find.text('Server is down'), findsOneWidget);
      await t.tap(find.text('Try again'));
      await t.pumpAndSettle();
      expect(find.text('loaded'), findsOneWidget);
      expect(calls, 2);
    });

    testWidgets('EmptyState renders title and message', (t) async {
      await t.pumpWidget(wrap(const EmptyState(icon: Icons.inbox, title: 'Nothing here', message: 'Try later')));
      expect(find.text('Nothing here'), findsOneWidget);
      expect(find.text('Try later'), findsOneWidget);
    });

    testWidgets('ResponsiveWrap uses one column when narrow', (t) async {
      t.view.physicalSize = const Size(300, 800); t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(wrap(const ResponsiveWrap(minWidth: 240, children: [SizedBox(key: Key('a'), height: 10), SizedBox(key: Key('b'), height: 10)])));
      expect(t.getTopLeft(find.byKey(const Key('a'))).dy, lessThan(t.getTopLeft(find.byKey(const Key('b'))).dy));
    });

    testWidgets('FadeSlideIn shows its child', (t) async {
      await t.pumpWidget(wrap(const FadeSlideIn(delayMs: 100, child: Text('hello'))));
      await t.pumpAndSettle();
      expect(find.text('hello'), findsOneWidget);
    });
  });
}

String _fmt(num n) => 'n=${n.round()}';
