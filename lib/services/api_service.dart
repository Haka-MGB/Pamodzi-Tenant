import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

const apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'https://pamodzi-pms.vercel.app',
);

class ApiException implements Exception {
  ApiException(this.message, [this.status = 0]);
  final String message;
  final int status;
  @override
  String toString() => message;
}

/// The server accepts an upload only when its type is declared, so read it from the file's first bytes.
String? imageType(List<int> b) {
  bool at(int i, List<int> sig) =>
      b.length >= i + sig.length &&
      List.generate(sig.length, (j) => b[i + j] == sig[j]).every((x) => x);
  if (at(0, [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (at(0, [0x89, 0x50, 0x4E, 0x47])) return 'image/png';
  if (at(0, [0x52, 0x49, 0x46, 0x46]) && at(8, [0x57, 0x45, 0x42, 0x50]))
    return 'image/webp';
  return null;
}

class ApiService {
  ApiService({this.baseUrl = apiUrl, http.Client? client})
      : _client = client ?? http.Client();
  final String baseUrl;
  final http.Client _client;
  String? token;
  void Function()? onUnauthorized;

  Future<Map<String, dynamic>> get(String path) => _send(path, null);
  Future<Map<String, dynamic>> getApp(String path) => _sendApp(path);
  Future<Map<String, dynamic>> post(String path, Map<String, Object> body) =>
      _send(path, body, method: 'POST');
  Future<Map<String, dynamic>> patch(String path, Map<String, Object> body) =>
      _send(path, body, method: 'PATCH');

  void _checkBaseUrl() {
    if (baseUrl.isEmpty)
      throw ApiException('No server set. Build with --dart-define=API_URL=...');
    if (const bool.fromEnvironment('dart.vm.product') &&
        !baseUrl.startsWith('https://')) {
      throw ApiException('The server address must use https.');
    }
  }

  Uri _uri(String path) {
    if (kIsWeb) {
      return Uri.parse('$baseUrl/api/tenant$path');
    }
    return Uri.parse('$baseUrl/api/tenant$path');
  }

  Future<Map<String, dynamic>> upload(String path, Uint8List bytes) async {
    _checkBaseUrl();
    final type = imageType(bytes);
    if (type == null) throw ApiException('Choose a JPEG, PNG or WebP image.');
    if (bytes.length > 5 * 1024 * 1024)
      throw ApiException('The image must be 5 MB or smaller.');
    final request = http.MultipartRequest('POST', _uri(path));
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.files.add(http.MultipartFile.fromBytes('file', bytes,
        filename: 'upload.${type.split('/').last}',
        contentType: MediaType.parse(type)));
    try {
      final streamed =
          await _client.send(request).timeout(const Duration(seconds: 30));
      return _decode(await http.Response.fromStream(streamed), path);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Upload failed. Check your connection and try again.');
    }
  }

  Future<Map<String, dynamic>> _send(String path, Map<String, Object>? body,
      {String method = 'GET'}) async {
    _checkBaseUrl();
    final headers = {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token'
    };
    try {
      final uri = _uri(path);
      final http.Response response;
      if (method == 'GET') {
        response = await _client
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 20));
      } else if (method == 'PATCH') {
        response = await _client
            .patch(uri, headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 20));
      } else {
        response = await _client
            .post(uri, headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 20));
      }

      return _decode(response, path);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(body == null || path == '/login' || path == '/register'
          ? 'Cannot reach the server. Check your connection.'
          : 'No reply from the server. Refresh and check before sending again.');
    }
  }

  Future<Map<String, dynamic>> _sendApp(String path) async {
    _checkBaseUrl();
    try {
      final response = await _client.get(Uri.parse(path), headers: const {
        'Accept': 'application/json'
      }).timeout(const Duration(seconds: 20));
      return _decode(response, path);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Cannot reach the server. Check your connection.');
    }
  }

  Map<String, dynamic> _decode(http.Response response, String path) {
    Object? data;
    try {
      data = jsonDecode(response.body);
    } catch (_) {}
    // A mistyped current password is also a 401, but the session is still good.
    final wrongPassword = path == '/password' &&
        data is Map &&
        data['error'] == 'Current password is incorrect.';
    if (response.statusCode == 401 && path != '/login' && !wrongPassword)
      onUnauthorized?.call();
    if (response.statusCode >= 300 || data is! Map<String, dynamic>) {
      final message = data is Map ? data['error'] : null;
      throw ApiException(
          message?.toString() ?? 'Server error (${response.statusCode}).',
          response.statusCode);
    }
    return data;
  }
}
