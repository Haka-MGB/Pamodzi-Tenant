import '../models/models.dart';
import '../services/api_service.dart';
import '../services/token_store.dart';

class TenantRepository {
  TenantRepository(this.api, this.store);
  final ApiService api;
  final TokenStore store;

  Future<bool> restore() async => (api.token = await store.read()) != null;

  Future<void> login(String email, String password) => _signIn('/login', {'email': email, 'password': password});

  Future<void> register({required String name, required String email, required String phone, required String password}) async {
    final res = await api.post('/register', {'name': name, 'email': email, 'phone': phone, 'password': password});
    if (res['verificationRequired'] == true) {
      throw ApiException('Account created. Check your email and verify it before signing in.');
    }
    await _saveToken(res['token'] as String);
  }

  Future<void> _signIn(String path, Map<String, Object> body) async {
    final res = await api.post(path, body);
    await _saveToken(res['token'] as String);
  }

  Future<void> _saveToken(String value) async {
    api.token = value;
    await store.write(value);
  }

  Future<void> logout() async {
    api.token = null;
    await store.clear();
  }

  Future<Profile> loadProfile() async => Profile.fromJson(await api.get('/me'));
  Future<bool> updateProfile({required String name, required String email, required String phone}) async {
    final res = await api.patch('/profile', {'name': name, 'email': email, 'phone': phone});
    return res['emailVerificationRequired'] == true;
  }

  Future<void> resendEmailVerification() async {
    await api.post('/verification/resend', const {});
  }

  Future<void> changePassword(String currentPassword, String newPassword) async {
    final res = await api.patch('/password', {'currentPassword': currentPassword, 'newPassword': newPassword});
    await _saveToken(res['token'] as String);
  }

  Future<void> requestPasswordReset(String email) async {
    await api.post('/password/forgot', {'email': email});
  }

  Future<List<TenantNotification>> loadNotifications() async {
    final res = await api.get('/notifications');
    return [for (final item in res['notifications'] as List) TenantNotification.fromJson(item as Map<String, dynamic>)];
  }

  Future<void> markNotificationRead(String id) async {
    await api.patch('/notifications/$id', const {});
  }

  Future<List<Map<String, dynamic>>> availableUnits(String code) async {
    final res = await api.get('/connect?code=${Uri.encodeQueryComponent(code)}');
    return [for (final item in (res['units'] as List? ?? const [])) Map<String, dynamic>.from(item as Map)];
  }

  Future<void> connect(String code, String unitId) =>
      api.post('/connect', {'code': code, 'unitId': unitId});

  Future<void> acceptInvitation(String token) => api.post('/invitation', {'token': token});

  Future<Tenancy> loadTenancy(String linkId) async => Tenancy.fromJson(await api.get('/links/$linkId'));

  Future<String> submitPayment(String linkId, {required double amount, required String method, required String period, required String transactionId}) async {
    final res = await api.post('/links/$linkId/payments', {
      'amount': amount, 'method': method, 'period': period, 'transactionId': transactionId,
    });
    return res['paymentId'] as String;
  }

  Future<void> uploadPaymentProof(String linkId, String paymentId, String filePath) =>
      api.upload('/links/$linkId/payments/$paymentId/proof', filePath);

  Future<String> reportIssue(String linkId, {required String title, required String description, required String category, required String priority}) async {
    final res = await api.post('/links/$linkId/issues', {
      'title': title, 'description': description, 'category': category, 'priority': priority,
    });
    return res['issueId'] as String;
  }

  Future<void> uploadIssuePhoto(String linkId, String issueId, String filePath) =>
      api.upload('/links/$linkId/issues/$issueId/photo', filePath);
}
