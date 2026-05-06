import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/api_constants.dart';
import 'storage_service.dart';

class ApiService {
  static const _requestTimeout = Duration(seconds: 30);
  final StorageService _storageService;

  ApiService(this._storageService);

  Future<Map<String, String>> _getHeaders() async {
    final token = await _storageService.getToken();
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<Map<String, dynamic>> get(String endpoint) async {
    final headers = await _getHeaders();
    final uri = _buildUri(endpoint);
    _logRequest('GET', uri);
    try {
      final response = await http.get(
        uri,
        headers: headers,
      ).timeout(_requestTimeout);
      _logResponse('GET', uri, response);
      return await _handleResponse(response);
    } catch (e) {
      _logError('GET', uri, e);
      throw _normalizeException(e);
    }
  }

  Future<Map<String, dynamic>> post(String endpoint, Map<String, dynamic> body) async {
    final headers = await _getHeaders();
    final uri = _buildUri(endpoint);
    _logRequest('POST', uri, body: body);
    try {
      final response = await http.post(
        uri,
        headers: headers,
        body: jsonEncode(body),
      ).timeout(_requestTimeout);
      _logResponse('POST', uri, response);
      return await _handleResponse(response);
    } catch (e) {
      _logError('POST', uri, e);
      throw _normalizeException(e);
    }
  }

  Future<Map<String, dynamic>> put(String endpoint, [Map<String, dynamic>? body]) async {
    final headers = await _getHeaders();
    final uri = _buildUri(endpoint);
    _logRequest('PUT', uri, body: body);
    try {
      final response = await http.put(
        uri,
        headers: headers,
        body: body != null ? jsonEncode(body) : null,
      ).timeout(_requestTimeout);
      _logResponse('PUT', uri, response);
      return await _handleResponse(response);
    } catch (e) {
      _logError('PUT', uri, e);
      throw _normalizeException(e);
    }
  }

  Uri _buildUri(String endpoint) {
    final base = ApiConstants.baseUrl.endsWith('/')
        ? ApiConstants.baseUrl.substring(0, ApiConstants.baseUrl.length - 1)
        : ApiConstants.baseUrl;
    final path = endpoint.startsWith('/') ? endpoint : '/$endpoint';
    return Uri.parse('$base$path');
  }

  Future<Map<String, dynamic>> _handleResponse(http.Response response) async {
    final body = _tryDecodeBody(response.body);

    if (response.statusCode == 401) {
      await _storageService.deleteToken();
      throw ApiException(_getMessage(body, 'Session expired. Please log in again.'), 401);
    }

    if (response.statusCode == 403) {
      throw ApiException(_getMessage(body, 'Access denied.'), 403);
    }

    if (response.statusCode >= 500) {
      throw ApiException(_getMessage(body, 'Server error. Please try again later.'), response.statusCode);
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(_getMessage(body, 'Request failed. Please try again.'), response.statusCode);
    }

    if (body == null) {
      throw ApiException('Server returned an empty or invalid response.', response.statusCode);
    }

    return body;
  }

  Map<String, dynamic>? _tryDecodeBody(String body) {
    if (body.trim().isEmpty) return null;

    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      return null;
    }

    return null;
  }

  String _getMessage(Map<String, dynamic>? body, String fallback) {
    final message = body?['message'];
    if (message is String && message.trim().isNotEmpty) return message;
    return fallback;
  }

  Exception _normalizeException(Object error) {
    if (error is ApiException) return error;
    if (error is http.ClientException) {
      return ApiException('Unable to connect to the server. Please check your network.', 0);
    }
    if (error is TimeoutException) {
      return ApiException('Request timed out. Please check the backend server and try again.', 0);
    }
    return ApiException('Something went wrong. Please try again.', 0);
  }

  void _logRequest(String method, Uri uri, {Map<String, dynamic>? body}) {
    if (!kDebugMode) return;
    debugPrint('[API] $method $uri');
    if (body != null) {
      debugPrint('[API] request body: ${jsonEncode(_redactSensitiveBody(body))}');
    }
  }

  void _logResponse(String method, Uri uri, http.Response response) {
    if (!kDebugMode) return;
    debugPrint('[API] $method $uri -> ${response.statusCode}');
    if (response.body.isNotEmpty) {
      debugPrint('[API] response body: ${_truncate(response.body)}');
    }
  }

  void _logError(String method, Uri uri, Object error) {
    if (!kDebugMode) return;
    debugPrint('[API] $method $uri error: $error');
  }

  Map<String, dynamic> _redactSensitiveBody(Map<String, dynamic> body) {
    return body.map((key, value) {
      final normalizedKey = key.toLowerCase();
      if (normalizedKey.contains('password') ||
          normalizedKey.contains('token') ||
          normalizedKey.contains('fingerprint')) {
        return MapEntry(key, '[redacted]');
      }
      return MapEntry(key, value);
    });
  }

  String _truncate(String value) {
    const limit = 1200;
    if (value.length <= limit) return value;
    return '${value.substring(0, limit)}... [truncated]';
  }
}

class ApiException implements Exception {
  final String message;
  final int statusCode;

  ApiException(this.message, this.statusCode);

  @override
  String toString() => message;
}
