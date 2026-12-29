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
  Map<String, String> get _headers => {'Content-Type':'application/json', if (_token != null) 'Authorization':'Bearer $_token'};

  Future<Map<String,dynamic>> _decode(http.Response response) async {
    Map<String,dynamic> data;
    try { final v=jsonDecode(utf8.decode(response.bodyBytes)); data=v is Map<String,dynamic>?v:<String,dynamic>{}; } catch (_) { data={}; }
    if(response.statusCode<200 || response.statusCode>=300) throw ApiException(data['message'] as String? ?? 'خطا در ارتباط با سرور',statusCode:response.statusCode);
    return data;
  }
  Future<Map<String,dynamic>> _get(String path) async => _decode(await _client.get(_uri(path),headers:_headers));
  Future<Map<String,dynamic>> _post(String path,Map<String,dynamic> body) async => _decode(await _client.post(_uri(path),headers:_headers,body:jsonEncode(body)));
  Future<Map<String,dynamic>> _delete(String path) async => _decode(await _client.delete(_uri(path),headers:_headers));

  Future<AppUser> login(String username,String password) async {
    final data=await _post('/auth/login',{'username':username.trim(),'password':password});
    final user=AppUser.fromLoginJson(data); _token=user.token; return user;
  }
  Future<List<Map<String,dynamic>>> getCourses() async {
    final data=await _get('/teacher/courses');
    return (data['courses'] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> createCourse({required String title,required String day,required String startTime,required String endTime}) async {
    await _post('/teacher/courses',{'title':title,'day':day,'startTime':startTime,'endTime':endTime});
  }
  Future<void> deleteCourse(int id) async { await _delete('/teacher/courses/$id'); }
  Future<List<Map<String,dynamic>>> getSessions(int courseId) async {
    final data=await _get('/teacher/courses/$courseId/sessions');
    return (data['sessions'] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<String> startSession(int courseId,String title) async => (await _post('/teacher/sessions/start',{'courseId':courseId,'title':title}))['sessionId'] as String;
  Future<void> deleteSession(String id) async { await _delete('/teacher/sessions/$id'); }
  Future<SessionCredential> getCredential(String id) async => SessionCredential.fromJson((await _get('/teacher/sessions/$id/credential'))['credential']);
  Future<void> stopSession(String id) async { await _post('/teacher/sessions/$id/stop',{}); }
  Future<List<Map<String,dynamic>>> getAttendance(String id) async {
    final data=await _get('/teacher/sessions/$id/attendance');
    return (data['records'] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<void> deleteAttendance(String sessionId,int attendanceId) async { await _delete('/teacher/sessions/$sessionId/attendance/$attendanceId'); }
  Future<void> submitGuestAttendance({required ScannedSession session,required String beaconCode,required String name,required String studentNumber,required String deviceId}) async {
    await _post('/attendance',{'sessionId':session.sessionId,'qrToken':session.qrToken,'beaconCode':beaconCode,'studentName':name,'studentNumber':studentNumber,'deviceId':deviceId});
  }
  void logout(){_token=null;}
}
