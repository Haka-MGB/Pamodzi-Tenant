import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  static const _storage = FlutterSecureStorage();
  @override
  Future<String?> read() => _storage.read(key: 'token');
  @override
  Future<void> write(String token) => _storage.write(key: 'token', value: token);
  @override
  Future<void> clear() => _storage.delete(key: 'token');
}
