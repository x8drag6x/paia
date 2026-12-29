import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/app_user.dart';
import '../models/session_credential.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  final http.Client _client = http.Client();
  String? _token;

  Uri _uri(String path) => Uri.parse('${AppConfig.apiBaseUrl}$path');

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _client.post(
      _uri(path),
      headers: _headers,
      body: jsonEncode(body),
    );
    return _decode(response);
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final response = await _client.get(_uri(path), headers: _headers);
    return _decode(response);
  }

  Future<Map<String, dynamic>> _decode(http.Response response) async {
    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      data = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      data = <String, dynamic>{};
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        data['message'] as String? ??
            data['detail'] as String? ??
            'خطا در ارتباط با سرور',
        statusCode: response.statusCode,
      );
    }

    return data;
  }

  Future<AppUser> login(String username, String password) async {
    final data = await _post('/auth/login', {
      'username': username.trim(),
      'password': password,
    });
    final user = AppUser.fromLoginJson(data);
    _token = user.token;
    return user;
  }

  Future<String> startSession() async {
    final data = await _post('/teacher/sessions/start', {});
    return data['sessionId'] as String;
  }

  Future<SessionCredential> getCredential(String sessionId) async {
    final data = await _get('/teacher/sessions/$sessionId/credential');
    return SessionCredential.fromJson(data['credential'] as Map<String, dynamic>);
  }

  Future<void> stopSession(String sessionId) async {
    await _post('/teacher/sessions/$sessionId/stop', {});
  }

  Future<List<Map<String, dynamic>>> getAttendance(String sessionId) async {
    final data = await _get('/teacher/sessions/$sessionId/attendance');
    final records = data['records'] as List<dynamic>? ?? [];
    return records
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> submitAttendance(
    ScannedSession session,
    String beaconCode,
  ) async {
    await _post('/attendance', {
      'sessionId': session.sessionId,
      'qrToken': session.qrToken,
      'beaconCode': beaconCode,
    });
  }

  void logout() {
    _token = null;
  }

  void dispose() {
    _client.close();
  }
}
