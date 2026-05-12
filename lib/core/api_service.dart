import 'dart:convert';
import 'package:http/http.dart' as http;

/// Models
class EnrolledUser {
  final int id;
  final String name;
  final String srn;
  final String enrolledAt;

  EnrolledUser({
    required this.id,
    required this.name,
    required this.srn,
    required this.enrolledAt,
  });

  factory EnrolledUser.fromJson(Map<String, dynamic> j) => EnrolledUser(
        id: j['id'] as int,
        name: j['name'] as String,
        srn: j['srn'] as String,
        enrolledAt: j['enrolled_at'] as String,
      );
}

class VerifyResult {
  final bool matched;
  final String? name;
  final String? srn;
  final double? score;
  final String? error;

  VerifyResult({
    required this.matched,
    this.name,
    this.srn,
    this.score,
    this.error,
  });

  factory VerifyResult.fromJson(Map<String, dynamic> j) => VerifyResult(
        matched: j['matched'] as bool? ?? false,
        name: j['name'] as String?,
        srn: j['srn'] as String?,
        score: (j['score'] as num?)?.toDouble(),
        error: j['error'] as String?,
      );

  factory VerifyResult.error(String msg) =>
      VerifyResult(matched: false, error: msg);
}

class EnrollResult {
  final bool success;
  final String? message;
  final String? error;
  final int? framesUsed;

  EnrollResult({
    required this.success,
    this.message,
    this.error,
    this.framesUsed,
  });

  factory EnrollResult.fromJson(Map<String, dynamic> j) => EnrollResult(
        success: j['success'] as bool? ?? false,
        message: j['message'] as String?,
        error: j['error'] as String?,
        framesUsed: j['frames_used'] as int?,
      );

  factory EnrollResult.error(String msg) =>
      EnrollResult(success: false, error: msg);
}

/// ApiService — thin wrapper around the Flask backend REST API.
/// Change [baseUrl] to match your server's IP address.
class ApiService {
  // ─── Configuration ───────────────────────────────────────────────────────
  /// IMPORTANT: Replace <your-ip> with the machine running Flask.
  /// For Android emulator testing use 10.0.2.2 instead of localhost.
  static String baseUrl = 'http://192.168.1.100:5000';

  static final _client = http.Client();
  static const _timeout = Duration(seconds: 15);

  // ─── Enrollment ───────────────────────────────────────────────────────────
  /// POST /api/enroll — sends name, srn, and list of 5 base64 frames.
  static Future<EnrollResult> enroll({
    required String name,
    required String srn,
    required List<String> frames, // raw base64, no data-url prefix
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl/api/enroll'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'name': name,
              'srn': srn,
              'frames': frames
                  .map((f) => 'data:image/jpeg;base64,$f')
                  .toList(),
            }),
          )
          .timeout(_timeout);

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return EnrollResult.fromJson(json);
    } catch (e) {
      return EnrollResult.error('Network error: $e');
    }
  }

  // ─── Verification ─────────────────────────────────────────────────────────
  /// POST /api/verify — sends a single base64 frame for live verification.
  static Future<VerifyResult> verify(String base64Frame) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl/api/verify'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'frame': 'data:image/jpeg;base64,$base64Frame',
            }),
          )
          .timeout(_timeout);

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return VerifyResult.fromJson(json);
    } catch (e) {
      return VerifyResult.error('Network error: $e');
    }
  }

  // ─── List Users ───────────────────────────────────────────────────────────
  /// GET /api/users — returns list of enrolled users.
  static Future<List<EnrolledUser>> getUsers() async {
    try {
      final response = await _client
          .get(Uri.parse('$baseUrl/api/users'))
          .timeout(_timeout);

      final list = jsonDecode(response.body) as List<dynamic>;
      return list.map((e) => EnrolledUser.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  // ─── Delete User ──────────────────────────────────────────────────────────
  /// DELETE /api/users/<srn>
  static Future<bool> deleteUser(String srn) async {
    try {
      final response = await _client
          .delete(Uri.parse('$baseUrl/api/users/$srn'))
          .timeout(_timeout);
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return json['success'] as bool? ?? false;
    } catch (_) {
      return false;
    }
  }
}
