import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pamodzi_tenant/main.dart';
import 'package:pamodzi_tenant/models/models.dart';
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

TenantRepository repo(int status, Object body, MemoryStore store) =>
    TenantRepository(
      ApiService(
        baseUrl: 'https://test',
        client: MockClient(
          (_) async => http.Response(jsonEncode(body), status),
        ),
      ),
      store,
    );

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
    final api = ApiService(
      baseUrl: 'https://test',
      client: MockClient((r) async {
        sent = latin1.decode(r.bodyBytes);
        return http.Response('{}', 200);
      }),
    );
    await api.upload('/x', Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]));
    expect(sent, contains('content-type: image/jpeg'));
    await expectLater(
      api.upload('/x', Uint8List.fromList([1, 2, 3])),
      throwsA(isA<ApiException>()),
    );
  });

  test('a wrong current password keeps the session', () async {
    final store = MemoryStore()..value = 'tok';
    final r = repo(401, {'error': 'Current password is incorrect.'}, store);
    final s = SessionViewModel(r);
    await s.restore();
    await expectLater(
      r.changePassword('wrong', 'newpassword1'),
      throwsA(isA<ApiException>()),
    );
    await Future<void>.delayed(Duration.zero);
    expect(s.signedIn, true);
    expect(store.value, 'tok');
  });

  test('available unit lookup uses the entered landlord code', () async {
    String? requestedPath;
    final api = ApiService(
      baseUrl: 'https://test',
      client: MockClient((request) async {
        requestedPath = request.url.path;
        expect(request.url.queryParameters['code'], 'ABCD2345');
        return http.Response(jsonEncode({'units': [{'id': 'unit-1'}]}), 200);
      }),
    );
    final units = await TenantRepository(api, MemoryStore()).availableUnits('ABCD2345');
    expect(requestedPath, '/api/tenant/connect');
    expect(units.single['id'], 'unit-1');
  });

  test('connection request includes the selected unit', () async {
    Map<String, dynamic>? sent;
    final api = ApiService(
      baseUrl: 'https://test',
      client: MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{}', 201);
      }),
    );
    await TenantRepository(api, MemoryStore()).connect('ABCD2345', 'unit-1');
    expect(sent, {'code': 'ABCD2345', 'unitId': 'unit-1'});
  });

  test('failed login saves no token', () async {
    final store = MemoryStore();
    final s = SessionViewModel(
      repo(401, {'error': 'Invalid email or password.'}, store),
    );
    await s.signIn('a@b.co', 'wrong');
    expect(s.signedIn, isNot(true));
    expect(store.value, null);
    expect(s.message, 'Invalid email or password.');
  });

  test('registration that needs email verification saves no token', () async {
    final store = MemoryStore();
    final s = SessionViewModel(
      repo(201, {'verificationRequired': true}, store),
    );
    await s.register(
      name: 'T',
      email: 't@x.co',
      phone: '',
      password: 'password123',
    );
    expect(s.checkEmail, true);
    expect(s.signedIn, isNot(true));
    expect(store.value, null);
  });

  test(
    'invoice detail reads the invoice envelope returned by the API',
    () async {
      final api = ApiService(
        baseUrl: 'https://test',
        client: MockClient(
          (request) async => http.Response(
            jsonEncode({
              'invoice': {
                'id': 'inv-1',
                'period': 'December 2026',
                'status': 'pending',
                'totalAmount': 1700,
                'items': [],
              },
            }),
            200,
          ),
        ),
      );
      final invoice = await TenantRepository(
        api,
        MemoryStore(),
      ).loadInvoice('link-1', 'inv-1');
      expect(invoice.id, 'inv-1');
      expect(invoice.totalAmount, 1700);
    },
  );

  test(
    'verification resend sends the address without requiring a session token',
    () async {
      String? requestedPath;
      Map<String, dynamic>? sentBody;
      final api = ApiService(
        baseUrl: 'https://test',
        client: MockClient((request) async {
          requestedPath = request.url.path;
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          expect(request.headers.containsKey('Authorization'), false);
          return http.Response('{}', 200);
        }),
      );
      await TenantRepository(
        api,
        MemoryStore(),
      ).resendEmailVerification('tenant@example.com');
      expect(requestedPath, '/api/tenant/verification/resend');
      expect(sentBody, {'email': 'tenant@example.com'});
    },
  );

  test('payment rejection reason accepts the backend response field', () {
    final payment = Payment.fromJson({
      'id': 'p1',
      'status': 'rejected',
      'rejectionReason': 'Reference could not be verified.',
    });
    expect(payment.rejectionReason, 'Reference could not be verified.');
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
    final body = {
      'account': {'name': 'T', 'email': 't@x.co', 'phone': ''},
      'links': [],
    };
    await tester.pumpWidget(
      PamodziApp(repo: repo(200, body, MemoryStore()..value = 'token')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Find available units'), findsOneWidget);
  });

  testWidgets('starts at sign in', (tester) async {
    await tester.pumpWidget(PamodziApp(repo: repo(200, {}, MemoryStore())));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('New here? Create an account'), findsOneWidget);
  });
}
