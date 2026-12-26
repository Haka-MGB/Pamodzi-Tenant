import 'dart:convert';
import 'package:http/http.dart' as http;

const apiUrl = String.fromEnvironment('API_URL');

class ApiException implements Exception {
  ApiException(this.message, [this.status = 0]);
  final String message;
  final int status;
  @override
  String toString() => message;
}

class ApiService {
  ApiService({this.baseUrl = apiUrl, http.Client? client}) : _client = client ?? http.Client();
  final String baseUrl;
  final http.Client _client;
  String? token;
  void Function()? onUnauthorized;

  Future<Map<String, dynamic>> get(String path) => _send(path, null);
  Future<Map<String, dynamic>> post(String path, Map<String, Object> body) => _send(path, body, method: 'POST');
  Future<Map<String, dynamic>> patch(String path, Map<String, Object> body) => _send(path, body, method: 'PATCH');

  void _checkBaseUrl() {
    if (baseUrl.isEmpty) throw ApiException('No server set. Build with --dart-define=API_URL=...');
    if (const bool.fromEnvironment('dart.vm.product') && !baseUrl.startsWith('https://')) {
      throw ApiException('The server address must use https.');
    }
  }

  Uri _uri(String path) => Uri.parse('$baseUrl/api/tenant$path');

  Future<Map<String, dynamic>> upload(String path, String filePath) async {
    _checkBaseUrl();
    final request = http.MultipartRequest('POST', _uri(path));
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.files.add(await http.MultipartFile.fromPath('file', filePath));
    try {
      final streamed = await _client.send(request).timeout(const Duration(seconds: 30));
      return _decode(await http.Response.fromStream(streamed), path);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Upload failed. Check your connection and try again.');
    }
  }

  Future<Map<String, dynamic>> _send(String path, Map<String, Object>? body, {String method = 'GET'}) async {
    _checkBaseUrl();
    final headers = {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'};
    try {
      final uri = _uri(path);
      final http.Response response;
      if (method == 'GET') {
        response = await _client.get(uri, headers: headers).timeout(const Duration(seconds: 20));
      } else if (method == 'PATCH') {
        response = await _client.patch(uri, headers: headers, body: jsonEncode(body)).timeout(const Duration(seconds: 20));
      } else {
        response = await _client.post(uri, headers: headers, body: jsonEncode(body)).timeout(const Duration(seconds: 20));
      }
      return _decode(response, path);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(body == null || path == '/login' || path == '/register'
          ? 'Cannot reach the server. Check your connection.'
          : 'No reply from the server. Refresh and check before sending again.');
    }
  }

  Map<String, dynamic> _decode(http.Response response, String path) {
    Object? data;
    try { data = jsonDecode(response.body); } catch (_) {}
    if (response.statusCode == 401 && path != '/login') onUnauthorized?.call();
    if (response.statusCode >= 300 || data is! Map<String, dynamic>) {
      final message = data is Map ? data['error'] : null;
      throw ApiException(message?.toString() ?? 'Server error (${response.statusCode}).', response.statusCode);
    }
    return data;
  }
}
