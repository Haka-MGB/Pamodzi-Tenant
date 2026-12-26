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
  Future<Map<String, dynamic>> post(String path, Map<String, Object> body) => _send(path, body);

  Future<Map<String, dynamic>> _send(String path, Map<String, Object>? body) async {
    if (baseUrl.isEmpty) throw ApiException('No server set. Build with --dart-define=API_URL=...');
    // Release builds must use https; http is for local testing only.
    if (const bool.fromEnvironment('dart.vm.product') && !baseUrl.startsWith('https://')) {
      throw ApiException('The server address must use https.');
    }
    final uri = Uri.parse('$baseUrl/api/tenant$path');
    final headers = {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'};
    final http.Response res;
    try {
      res = await (body == null ? _client.get(uri, headers: headers) : _client.post(uri, headers: headers, body: jsonEncode(body)))
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ApiException(body == null || path == '/login' || path == '/register'
          ? 'Cannot reach the server. Check your connection.'
          : 'No reply from the server. Refresh and check before sending again.');
    }
    Object? data;
    try {
      data = jsonDecode(res.body);
    } catch (_) {}
    if (res.statusCode == 401 && path != '/login') onUnauthorized?.call();
    if (res.statusCode >= 300 || data is! Map<String, dynamic>) {
      final message = data is Map ? data['error'] : null;
      throw ApiException(message?.toString() ?? 'Server error (${res.statusCode}).', res.statusCode);
    }
    return data;
  }
}
