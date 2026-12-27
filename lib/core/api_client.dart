import 'dart:convert';
import 'package:http/http.dart' as http;
import 'preference_service.dart';

class ApiConfig {
  static const String baseUrl = 'https://alzahraamall.az3093.info/api/v1';
}

class ApiClient {
  static final ApiClient _instance = ApiClient._();
  factory ApiClient() => _instance;

  ApiClient._();

  String get baseUrl => ApiConfig.baseUrl;

  // دالة موحدة لبناء الـ URI لتقليل تكرار الكود
  Uri _buildUri(String path, {Map<String, String>? queryParams}) {
    final String cleanPath = path.startsWith('/') ? path : '/$path';
    var uri = Uri.parse('$baseUrl$cleanPath');
    if (queryParams != null && queryParams.isNotEmpty) {
      uri = uri.replace(queryParameters: queryParams);
    }
    return uri;
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? queryParams}) async {
    final uri = _buildUri(path, queryParams: queryParams);
    final headers = await _headers();
    final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> post(String path, {Map<String, dynamic>? body}) async {
    final uri = _buildUri(path);
    final headers = await _headers();
    final response = await http.post(
      uri,
      headers: headers,
      body: jsonEncode(body ?? {}),
    ).timeout(const Duration(seconds: 30));
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> put(String path, {Map<String, dynamic>? body}) async {
    final uri = _buildUri(path);
    final headers = await _headers();
    final response = await http.put(
      uri,
      headers: headers,
      body: jsonEncode(body ?? {}),
    ).timeout(const Duration(seconds: 30));
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> delete(String path) async {
    final uri = _buildUri(path);
    final headers = await _headers();
    final response = await http.delete(uri, headers: headers).timeout(const Duration(seconds: 30));
    return _handleResponse(response);
  }

  Future<Map<String, String>> _headers() async {
    final token = await PreferenceService.getToken();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      decoded = response.body;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is List) return {'data': decoded};
      return {'message': decoded.toString()};
    }
    
    String message = 'حدث خطأ ما (${response.statusCode})';
    dynamic errors;

    if (decoded is Map) {
      message = decoded['message'] ?? decoded['error'] ?? message;
      // استخراج أخطاء التحقق (Validation Errors) إذا وجدت
      if (decoded['errors'] != null) {
        errors = decoded['errors'];
        // محاولة جلب أول خطأ لعرضه للمستخدم بشكل مباشر
        if (errors is Map && errors.isNotEmpty) {
          final firstError = errors.values.first;
          if (firstError is List && firstError.isNotEmpty) {
            message = firstError.first.toString();
          }
        }
      }
    } else if (decoded is String && decoded.isNotEmpty) {
      message = decoded.contains('<html>') ? 'خطأ في السيرفر' : decoded;
    }
    
    throw ApiException(response.statusCode, message, errors: errors);
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final dynamic errors;
  
  ApiException(this.statusCode, this.message, {this.errors});

  bool get isUnauthorized => statusCode == 401;
  bool get isNotFound => statusCode == 404;
  bool get isServerError => statusCode >= 500;
  bool get isBadRequest => statusCode == 400;

  @override
  String toString() => message;
}
