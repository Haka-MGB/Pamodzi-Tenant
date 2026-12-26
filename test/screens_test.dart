import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pamodzi_tenant/main.dart';
import 'package:pamodzi_tenant/repositories/tenant_repository.dart';
import 'package:pamodzi_tenant/services/api_service.dart';
import 'package:pamodzi_tenant/widgets/common.dart';

import 'widget_test.dart' show MemoryStore;

// Test data only. The app itself never contains sample data.
final profile = {
  'account': {'name': 'Test Tenant', 'email': 't@x.co', 'phone': '0970000000'},
  'links': [
    {'id': 'l1', 'status': 'approved', 'landlord': 'Test Landlord', 'unit': 'A3', 'property': 'Test Estate'}
  ],
};
final tenancy = {
  'readOnly': false,
  'tenant': {'name': 'Test Tenant', 'unit': 'A3', 'property': 'Test Estate', 'rent': 2200, 'leaseStart': '2026-01-01', 'leaseEnd': '2026-12-31'},
  'summary': {
    'period': 'December 2026', 'confirmed': 0, 'pending': 200, 'remaining': 2200, 'arrearsTotal': 2420, 'lateFeesTotal': 220,
    'arrears': [{'period': 'November 2026', 'amount': 2200, 'dueDate': '2026-11-01', 'lateFee': 220}],
  },
  'payments': [
    {'id': 'p1', 'amount': 2200, 'method': 'Airtel Money', 'ref': 'R1', 'status': 'paid', 'date': '2026-10-02', 'period': 'October 2026'},
    {'id': 'p2', 'amount': 200, 'method': 'Cash', 'ref': 'R2', 'status': 'pending', 'date': '2026-12-02', 'period': 'December 2026'},
  ],
  'issues': [
    {'id': 'i1', 'title': 'Kitchen tap leaking at the base of the sink', 'category': 'Plumbing', 'priority': 'high', 'status': 'open', 'date': '2026-12-20'}
  ],
};
final alerts = {
  'notifications': [
    {'id': 'n1', 'title': 'Payment confirmed', 'message': 'October rent confirmed.', 'created_at': '2026-10-03T08:00:00Z'}
  ],
};

PamodziApp app() {
  final client = MockClient((request) async {
    final path = request.url.path;
    final Object body = request.method == 'POST'
        ? {'paymentId': 'p3'}
        : path.endsWith('/me')
            ? profile
            : path.endsWith('/notifications')
                ? alerts
                : tenancy;
    return http.Response(jsonEncode(body), 200);
  });
  return PamodziApp(repo: TenantRepository(ApiService(baseUrl: 'https://test', client: client), MemoryStore()..value = 'token'));
}

Future<void> tab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
  await tester.pumpAndSettle();
}

Future<void> show(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

void main() {
  test('money has thousands separators', () {
    expect(kwacha(2200), 'K 2,200.00');
    expect(kwacha(1000000), 'K 1,000,000.00');
    expect(kwacha(5), 'K 5.00');
  });

  // A layout overflow fails these tests.
  for (final (name, size, scale, mode) in [
    ('a normal phone', const Size(390, 844), 1.0, Brightness.light),
    ('a small phone with large text in dark mode', const Size(320, 640), 1.5, Brightness.dark),
  ]) {
    testWidgets('every tab opens on $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      tester.platformDispatcher.platformBrightnessTestValue = mode;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.text('Test Tenant'), findsOneWidget);
      await show(tester, find.text('Quick actions'.toUpperCase()));
      for (final label in ['Payments', 'Repairs', 'Alerts', 'Profile']) {
        await tab(tester, label);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('payments can be filtered', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tab(tester, 'Payments');
    expect(find.text('October 2026'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Pending'));
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsNothing);
    expect(find.text('December 2026'), findsOneWidget);
  });

  testWidgets('receipts list only confirmed payments', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await show(tester, find.text('Receipts'));
    await tester.tap(find.text('Receipts'));
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('December 2026'), findsNothing);
  });

  testWidgets('a submitted payment ends on the success screen', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await show(tester, find.text('Submit a payment'));
    await tester.tap(find.text('Submit a payment'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Transaction ID (optional for cash)'), 'TX12345');
    await show(tester, find.text('Submit for confirmation'));
    await tester.tap(find.text('Submit for confirmation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    expect(find.text('Payment submitted'), findsOneWidget);
    await show(tester, find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
