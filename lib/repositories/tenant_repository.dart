import 'dart:typed_data';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/token_store.dart';

class TenantRepository {
  TenantRepository(this.api, this.store);
  final ApiService api;
  final TokenStore store;

  Future<bool> restore() async => (api.token = await store.read()) != null;

  Future<bool> login(String email, String password) =>
      _signIn('/login', {'email': email, 'password': password});

  Future<bool> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) =>
      _signIn('/register', {
        'name': name,
        'email': email,
        'phone': phone,
        'password': password,
      });

  /// False means the server wants the email verified before signing in.
  Future<bool> _signIn(String path, Map<String, Object> body) async {
    final res = await api.post(path, body);
    if (res['verificationRequired'] == true) return false;
    await _saveToken(res['token'] as String);
    return true;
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
  Future<bool> updateProfile({
    required String name,
    required String email,
    required String phone,
  }) async {
    final res = await api.patch('/profile', {
      'name': name,
      'email': email,
      'phone': phone,
    });
    return res['emailVerificationRequired'] == true;
  }

  Future<void> resendEmailVerification([String? email]) async {
    await api.post(
      '/verification/resend',
      email == null ? const {} : {'email': email},
    );
  }

  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    final res = await api.patch('/password', {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
    await _saveToken(res['token'] as String);
  }

  Future<void> requestPasswordReset(String email) async {
    await api.post('/password/forgot', {'email': email});
  }

  Future<List<TenantNotification>> loadNotifications() async {
    final res = await api.get('/notifications');
    return [
      for (final item in res['notifications'] as List)
        TenantNotification.fromJson(item as Map<String, dynamic>),
    ];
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

  Future<Tenancy> loadTenancy(String linkId) async =>
      Tenancy.fromJson(await api.get('/links/$linkId'));

  Future<String> submitPayment(
    String linkId, {
    required double amount,
    required String method,
    required String period,
    required String transactionId,
    String? invoiceId,
  }) async {
    final body = <String, Object>{
      'amount': amount,
      'method': method,
      'period': period,
      'transactionId': transactionId,
      if (invoiceId != null && invoiceId.isNotEmpty) 'invoiceId': invoiceId,
    };
    final res = await api.post('/links/$linkId/payments', body);
    return res['paymentId'] as String;
  }

  Future<void> uploadPaymentProof(
    String linkId,
    String paymentId,
    Uint8List bytes,
  ) =>
      api.upload('/links/$linkId/payments/$paymentId/proof', bytes);

  /// Fetch the full invoice list for a tenancy link.
  Future<List<Invoice>> loadInvoices(String linkId) async {
    final res = await api.get('/links/$linkId/invoices');
    return [
      for (final iv in (res['invoices'] as List? ?? const []))
        Invoice.fromJson(iv as Map<String, dynamic>),
    ];
  }

  /// Fetch a single invoice with full detail.
  Future<Invoice> loadInvoice(String linkId, String invoiceId) async {
    final res = await api.get('/links/$linkId/invoices/$invoiceId');
    return Invoice.fromJson(res['invoice'] as Map<String, dynamic>);
  }

  Future<String> reportIssue(
    String linkId, {
    required String title,
    required String description,
    required String category,
    required String priority,
  }) async {
    final res = await api.post('/links/$linkId/issues', {
      'title': title,
      'description': description,
      'category': category,
      'priority': priority,
    });
    return res['issueId'] as String;
  }

  Future<void> uploadIssuePhoto(
    String linkId,
    String issueId,
    Uint8List bytes,
  ) =>
      api.upload('/links/$linkId/issues/$issueId/photo', bytes);
}
