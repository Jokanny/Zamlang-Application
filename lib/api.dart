import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

class ApiException implements Exception {
  ApiException(this.message, [this.status]);

  final String message;
  final int? status;

  bool get unauthorized => status == 401;

  @override
  String toString() => message;
}

/// Talks to the Flask backend. Every call throws [ApiException] on failure,
/// with a message that can be shown to the learner as-is.
class ApiClient {
  ApiClient({required this.baseUrl, http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final String baseUrl;
  final http.Client _http;
  String? token;

  static const _timeout = Duration(seconds: 15);

  Future<Json> _send(String method, String path, [Json? body]) async {
    final uri = Uri.parse('$baseUrl/api$path');
    final headers = {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };

    final http.Response res;
    try {
      res = await (method == 'GET'
              ? _http.get(uri, headers: headers)
              : _http.post(uri, headers: headers, body: jsonEncode(body ?? const {})))
          .timeout(_timeout);
    } on TimeoutException {
      throw ApiException('The server took too long to answer. Please try again.');
    } catch (_) {
      throw ApiException("Can't reach the server. Check your connection.");
    }

    Json data = const {};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Json) data = decoded;
    } on FormatException {
      // Not JSON (e.g. a proxy error page); fall through to the status check.
    }
    if (res.statusCode >= 400) {
      throw ApiException(data['error'] as String? ?? 'Something went wrong (${res.statusCode}).', res.statusCode);
    }
    return data;
  }

  Future<Session> login(String username, String password) async =>
      Session.fromJson(await _send('POST', '/auth/login', {'username': username, 'password': password}));

  Future<Session> signup(String username, String displayName, String password) async => Session.fromJson(
      await _send('POST', '/auth/signup', {'username': username, 'display_name': displayName, 'password': password}));

  Future<Me> me() async => Me.fromJson(await _send('GET', '/me'));

  Future<List<CourseSummary>> courses() async {
    final data = await _send('GET', '/courses');
    return [for (final c in data['courses'] as List) CourseSummary.fromJson(c as Json)];
  }

  Future<CourseDetail> course(String language) async =>
      CourseDetail.fromJson(await _send('GET', '/courses/${Uri.encodeComponent(language)}'));

  Future<LessonStart> startLesson(String language, String lessonId) async => LessonStart.fromJson(
      await _send('POST', '/lessons/${Uri.encodeComponent(language)}/${Uri.encodeComponent(lessonId)}/start'));

  Future<AnswerResult> answer(int attemptId, int index, String response) async =>
      AnswerResult.fromJson(await _send('POST', '/attempts/$attemptId/answer', {'index': index, 'response': response}));

  Future<LessonResult> complete(int attemptId) async =>
      LessonResult.fromJson(await _send('POST', '/attempts/$attemptId/complete'));
}
