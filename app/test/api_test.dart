import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sunrise_school/core/api.dart';

ApiClient clientFor(Future<http.Response> Function(http.Request) h) =>
    ApiClient(baseUrl: 'http://api.test', client: MockClient(h));

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

void main() {
  test('GET sends token and query, returns parsed body', () async {
    late http.Request seen;
    final api = clientFor((r) async { seen = r; return json({'ok': true, 'students': []}); });
    api.token = 'abc';
    final res = await api.get('/students', query: {'class': '7-A'});
    expect(res['ok'], true);
    expect(seen.url.toString(), 'http://api.test/students?class=7-A');
    expect(seen.headers['authorization'], 'Bearer abc');
  });

  test('POST sends json body', () async {
    late http.Request seen;
    final api = clientFor((r) async { seen = r; return json({'ok': true}); });
    await api.post('/auth/login', {'userId': 'x', 'password': 'y'});
    expect(jsonDecode(seen.body), {'userId': 'x', 'password': 'y'});
    expect(seen.method, 'POST');
  });

  test('4xx becomes ApiException with the server message', () async {
    final api = clientFor((r) async => json({'ok': false, 'error': 'This fee is already paid'}, 409));
    expect(
      () => api.post('/fees/1/collect'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', 'This fee is already paid').having((e) => e.status, 'status', 409)),
    );
  });

  test('401 with a token calls onUnauthorized once per request', () async {
    var n = 0;
    final api = clientFor((r) async => json({'ok': false, 'error': 'Please sign in again'}, 401));
    api.token = 't';
    api.onUnauthorized = () => n++;
    await expectLater(api.get('/me'), throwsA(isA<ApiException>()));
    expect(n, 1);
  });

  test('401 without a token (bad login) does not trigger logout', () async {
    var n = 0;
    final api = clientFor((r) async => json({'ok': false, 'error': 'User ID or password is wrong'}, 401));
    api.onUnauthorized = () => n++;
    await expectLater(api.post('/auth/login', {}), throwsA(isA<ApiException>()));
    expect(n, 0);
  });

  test('network failure gives a friendly message with status 0', () async {
    final api = clientFor((r) async => throw http.ClientException('boom'));
    expect(() => api.get('/me'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 0).having((e) => e.message, 'message', contains('internet'))));
  });

  test('non-json reply is handled', () async {
    final api = clientFor((r) async => http.Response('<html>oops</html>', 502));
    expect(() => api.get('/me'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 502)));
  });

  test('list and obj helpers are null safe', () {
    final Json j = {'a': [{'x': 1}], 'o': {'k': 2}};
    expect(j.list('a').length, 1);
    expect(j.list('missing'), isEmpty);
    expect(j.obj('o')['k'], 2);
    expect(j.obj('missing'), isEmpty);
  });
}
