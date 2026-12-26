import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pamodzi_tenant/main.dart';
import 'package:pamodzi_tenant/repositories/tenant_repository.dart';
import 'package:pamodzi_tenant/services/api_service.dart';
import 'package:pamodzi_tenant/services/token_store.dart';
import 'package:pamodzi_tenant/viewmodels/session_viewmodel.dart';
import 'package:pamodzi_tenant/viewmodels/validators.dart';

// Fakes exist only in tests. The app itself never contains sample data.
class MemoryStore implements TokenStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String token) async => value = token;
  @override
  Future<void> clear() async => value = null;
}

TenantRepository repo(int status, Object body, MemoryStore store) => TenantRepository(
    ApiService(baseUrl: 'https://test', client: MockClient((_) async => http.Response(jsonEncode(body), status))), store);

void main() {
  test('validation', () {
    expect(normalizeCode('abcd-2345'), 'ABCD2345');
    expect(normalizeCode('ABCD234'), null);
    expect(normalizeCode('https://example.com'), null);
    expect(parseAmount('1000.50'), 1000.5);
    expect(parseAmount('-1'), null);
    expect(parseAmount('1e9'), null);
    expect(validTransactionId('', 'Cash'), true);
    expect(validTransactionId('', 'Airtel Money'), false);
  });

  test('uploads declare the image type and refuse other files', () async {
    String? sent;
    final api = ApiService(baseUrl: 'https://test', client: MockClient((r) async {
      sent = latin1.decode(r.bodyBytes);
      return http.Response('{}', 200);
    }));
    await api.upload('/x', Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]));
    expect(sent, contains('content-type: image/jpeg'));
    await expectLater(api.upload('/x', Uint8List.fromList([1, 2, 3])), throwsA(isA<ApiException>()));
  });

  test('a wrong current password keeps the session', () async {
    final store = MemoryStore()..value = 'tok';
    final r = repo(401, {'error': 'Current password is incorrect.'}, store);
    final s = SessionViewModel(r);
    await s.restore();
    await expectLater(r.changePassword('wrong', 'newpassword1'), throwsA(isA<ApiException>()));
    await Future<void>.delayed(Duration.zero);
    expect(s.signedIn, true);
    expect(store.value, 'tok');
  });

  test('failed login saves no token', () async {
    final store = MemoryStore();
    final s = SessionViewModel(repo(401, {'error': 'Invalid email or password.'}, store));
    await s.signIn('a@b.co', 'wrong');
    expect(s.signedIn, isNot(true));
    expect(store.value, null);
    expect(s.message, 'Invalid email or password.');
  });

  test('registration that needs email verification saves no token', () async {
    final store = MemoryStore();
    final s = SessionViewModel(repo(201, {'verificationRequired': true}, store));
    await s.register(name: 'T', email: 't@x.co', phone: '', password: 'password123');
    expect(s.checkEmail, true);
    expect(s.signedIn, isNot(true));
    expect(store.value, null);
  });

  test('expired session signs out and clears the token', () async {
    final store = MemoryStore()..value = 'old';
    final r = repo(401, {'error': 'Please sign in again.'}, store);
    final s = SessionViewModel(r);
    await s.restore();
    await expectLater(r.loadProfile(), throwsA(isA<ApiException>()));
    await Future<void>.delayed(Duration.zero);
    expect(s.signedIn, false);
    expect(store.value, null);
  });

  testWidgets('a new account is asked for a landlord code', (tester) async {
    final body = {'account': {'name': 'T', 'email': 't@x.co', 'phone': ''}, 'links': []};
    await tester.pumpWidget(PamodziApp(repo: repo(200, body, MemoryStore()..value = 'token')));
    await tester.pumpAndSettle();
    expect(find.text('Ask to connect'), findsOneWidget);
  });

  testWidgets('starts at sign in', (tester) async {
    await tester.pumpWidget(PamodziApp(repo: repo(200, {}, MemoryStore())));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
  });
}
