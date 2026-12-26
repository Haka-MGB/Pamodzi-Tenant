import '../models/models.dart';
import '../services/api_service.dart';
import '../services/token_store.dart';

class TenantRepository {
  TenantRepository(this.api, this.store);
  final ApiService api;
  final TokenStore store;

  Future<bool> restore() async => (api.token = await store.read()) != null;

  Future<bool> login(String email, String password) => _signIn('/login', {'email': email, 'password': password});

  Future<bool> register({required String name, required String email, required String phone, required String password}) =>
      _signIn('/register', {'name': name, 'email': email, 'phone': phone, 'password': password});

  /// False means the server wants the email verified before signing in.
  Future<bool> _signIn(String path, Map<String, Object> body) async {
    final res = await api.post(path, body);
    if (res['verificationRequired'] == true) return false;
    api.token = res['token'] as String;
    await store.write(api.token!);
    return true;
  }

  Future<void> logout() async {
    api.token = null;
    await store.clear();
  }

  Future<Profile> loadProfile() async => Profile.fromJson(await api.get('/me'));

  Future<void> connect(String code) => api.post('/connect', {'code': code});

  Future<Tenancy> loadTenancy(String linkId) async => Tenancy.fromJson(await api.get('/links/$linkId'));

  Future<void> submitPayment(String linkId, {required double amount, required String method, required String period, required String transactionId}) =>
      api.post('/links/$linkId/payments', {'amount': amount, 'method': method, 'period': period, 'transactionId': transactionId});

  Future<void> reportIssue(String linkId, {required String title, required String description, required String category, required String priority}) =>
      api.post('/links/$linkId/issues', {'title': title, 'description': description, 'category': category, 'priority': priority});
}
