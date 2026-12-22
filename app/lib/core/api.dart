import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

typedef Json = Map<String, dynamic>;

class ApiException implements Exception {
  ApiException(this.status, this.message);
  final int status;
  final String message;
  @override
  String toString() => message;
}

extension JsonList on Json {
  List<Json> list(String key) => ((this[key] as List?) ?? const []).cast<Json>();
  Json obj(String key) => (this[key] as Json?) ?? <String, dynamic>{};
}

class ApiClient {
  ApiClient({String? baseUrl, http.Client? client})
      : baseUrl = baseUrl ?? const String.fromEnvironment('API_URL', defaultValue: 'http://localhost:3000'),
        _http = client ?? http.Client();

  final String baseUrl;
  final http.Client _http;
  String? token;
  void Function()? onUnauthorized;

  Future<Json> get(String path, {Map<String, String>? query}) => _send('GET', path, query: query);
  Future<Json> post(String path, [Object? body]) => _send('POST', path, body: body ?? <String, dynamic>{});
  Future<Json> delete(String path) => _send('DELETE', path);

  Future<Json> _send(String method, String path, {Map<String, String>? query, Object? body}) async {
    final base = Uri.parse(baseUrl);
    final uri = base.replace(path: path, queryParameters: (query == null || query.isEmpty) ? null : query);
    final req = http.Request(method, uri)
      ..headers['content-type'] = 'application/json'
      ..headers['accept'] = 'application/json';
    if (token != null) req.headers['authorization'] = 'Bearer $token';
    if (body != null) req.body = jsonEncode(body);

    http.Response res;
    try {
      final streamed = await _http.send(req).timeout(const Duration(seconds: 20));
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException(0, 'The server is taking too long. Please try again.');
    } catch (_) {
      throw ApiException(0, 'Cannot reach the server. Please check your internet.');
    }

    Json data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes)) as Json;
    } catch (_) {
      throw ApiException(res.statusCode, 'The server sent an unexpected reply.');
    }
    if (res.statusCode == 401 && token != null) onUnauthorized?.call();
    if (res.statusCode >= 400) {
      throw ApiException(res.statusCode, (data['error'] ?? 'Something went wrong').toString());
    }
    return data;
  }
}
