import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pamodzi_tenant/main.dart';
import 'package:pamodzi_tenant/models/models.dart';
import 'package:pamodzi_tenant/repositories/tenant_repository.dart';
import 'package:pamodzi_tenant/services/api_service.dart';
import 'package:pamodzi_tenant/widgets/common.dart';

import 'widget_test.dart' show MemoryStore;

// Test data only. The app itself never contains sample data.
final profile = {
  'account': {'name': 'Test Tenant', 'email': 't@x.co', 'phone': '0970000000'},
  'links': [
    {
      'id': 'l1',
      'status': 'approved',
      'landlord': 'Test Landlord',
      'unit': 'A3',
      'property': 'Test Estate'
    }
  ],
};
final tenancy = {
  'readOnly': false,
  'tenant': {
    'name': 'Test Tenant',
    'unit': 'A3',
    'property': 'Test Estate',
    'rent': 2200,
    'leaseStart': '2026-01-01',
    'leaseEnd': '2026-12-31'
  },
  'summary': {
    'period': 'December 2026',
    'confirmed': 0,
    'pending': 200,
    'remaining': 2200,
    'arrearsTotal': 2420,
    'lateFeesTotal': 220,
    'arrears': [
      {
        'period': 'November 2026',
        'amount': 2200,
        'dueDate': '2026-11-01',
        'lateFee': 220
      }
    ],
  },
  'payments': [
    {
      'id': 'p1',
      'amount': 2200,
      'method': 'Airtel Money',
      'ref': 'R1',
      'status': 'paid',
      'date': '2026-10-02',
      'period': 'October 2026'
    },
    {
      'id': 'p2',
      'amount': 200,
      'method': 'Cash',
      'ref': 'R2',
      'status': 'pending',
      'date': '2026-12-02',
      'period': 'December 2026'
    },
  ],
  'issues': [
    {
      'id': 'i1',
      'title': 'Kitchen tap leaking at the base of the sink',
      'category': 'Plumbing',
      'priority': 'high',
      'status': 'open',
      'date': '2026-12-20'
    }
  ],
};
final alerts = {
  'notifications': [
    {
      'id': 'n1',
      'title': 'Payment confirmed',
      'message': 'October rent confirmed.',
      'created_at': '2026-10-03T08:00:00Z'
    }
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
  return PamodziApp(
      repo: TenantRepository(
          ApiService(baseUrl: 'https://test', client: client),
          MemoryStore()..value = 'token'));
}

Future<void> tab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
      of: find.byType(NavigationBar), matching: find.text(label)));
  await tester.pumpAndSettle();
}

Future<void> show(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200,
      scrollable: find.byType(Scrollable).first);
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
    (
      'a small phone with large text in dark mode',
      const Size(320, 640),
      1.5,
      Brightness.dark
    ),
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
      for (final label in ['Payments', 'Maintenance', 'Profile']) {
        await tab(tester, label);
        expect(tester.takeException(), isNull);
      }
    });
  }

  test('lease status follows the end date', () {
    final today = DateTime(2027, 1, 1);
    expect(leaseState('2026-12-31', today)!.expired, isTrue);
    expect(leaseState('2027-01-01', today)!.endsSoon, isTrue);
    expect(leaseState('2027-12-31', today)!.label, 'Active · ends 2027-12-31');
    expect(leaseState('', today), isNull);
  });

  testWidgets('dark mode can be chosen from the profile', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tab(tester, 'Profile');
    await show(tester, find.widgetWithText(ChoiceChip, 'Dark'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Dark'));
    await tester.pumpAndSettle();
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark);
  });

  testWidgets('a notification opens in full', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Alerts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Payment confirmed'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Notification'), findsOneWidget);
    expect(
        find.byWidgetPredicate((w) =>
            w is SelectableText && w.data == 'October rent confirmed.'),
        findsOneWidget);
  });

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
    await tester.enterText(
        find.widgetWithText(
            TextFormField, 'Transaction ID (optional for cash)'),
        'TX12345');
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

  test('models tolerate missing list fields and parse invoices', () {
    final bare = {
      'readOnly': false,
      'tenant': {'name': 'T', 'unit': 'U', 'property': 'P', 'rent': 100},
      'summary': {
        'period': 'December 2026',
        'remaining': 100,
        'confirmed': 0,
        'pending': 40
      },
    };
    final parsed = Tenancy.fromJson(bare);
    expect(parsed.payments, isEmpty);
    expect(parsed.issues, isEmpty); // previously a null-cast crash
    expect(parsed.documents, isEmpty);
    expect(parsed.invoices, isEmpty);
    expect(parsed.paymentDestinations, isEmpty);
    // availableToSubmit falls back to remaining when the server omits it.
    expect(parsed.summary!.availableToSubmit, 100);

    final withInvoices = Tenancy.fromJson(invoiceTenancy);
    expect(withInvoices.invoices.length, 3);
    expect(withInvoices.invoices.first.items.first.description, 'Monthly rent');
    expect(withInvoices.invoices.first.items.last.amount, 200);
    expect(withInvoices.invoices[1].statusLabel, 'Overdue');
    expect(withInvoices.invoices[2].isPaid, isTrue);
    expect(withInvoices.paymentDestinations.first.accountNumber, '0971112223');
    expect(withInvoices.paymentDestinations.last.isManual, isFalse);
    // A pending submission that covers the balance blocks a fresh full submission.
    expect(withInvoices.summary!.availableToSubmit, 0);
  });

  testWidgets('invoice list, detail and pay-form destination are reachable',
      (tester) async {
    await tester.pumpWidget(invoiceApp());
    await tester.pumpAndSettle();
    await tab(tester, 'Payments');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Invoices'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget); // overdue invoice row
    await tester.tap(find.text('December 2026'));
    await tester.pumpAndSettle();
    expect(
        find.widgetWithText(AppBar, 'Invoice · December 2026'), findsOneWidget);
    expect(find.text('Monthly rent'), findsOneWidget);
    expect(find.text('Water'), findsOneWidget);
    // The destination section lives below the fold in the detail ListView, so scroll to it.
    await show(tester, find.text('Submit payment · K 2,200.00'));
    await tester.pumpAndSettle();
    expect(
        find.byWidgetPredicate(
            (w) => w is SelectableText && w.data == '0971112223'),
        findsOneWidget);
    expect(find.text('Use your unit number as reference.'), findsOneWidget);
    expect(find.textContaining('collected automatically'), findsOneWidget);
    await tester.tap(find.text('Submit payment · K 2,200.00'));
    await tester.pumpAndSettle();
    // The pay form also renders the destination (the detail route behind it is now offstage).
    expect(
        find.byWidgetPredicate(
            (w) => w is SelectableText && w.data == '0971112223'),
        findsOneWidget);
    expect(find.text('Use your unit number as reference.'), findsOneWidget);
    // Only the destination matching the chosen method is rendered; the automated
    // collection notice is correctly absent from the manual payment form.
    expect(find.textContaining('collected automatically'), findsNothing);
  });

  testWidgets(
      'a balance fully covered by pending submissions does not reopen the pay form',
      (tester) async {
    await tester.pumpWidget(invoiceApp());
    await tester.pumpAndSettle();
    await show(tester, find.text('Submit payment'));
    await tester.tap(find.text('Submit payment'));
    await tester.pumpAndSettle();
    expect(find.text('Submit a payment'), findsNothing); // form never opened
    expect(find.text('Awaiting payment'),
        findsNothing); // and we landed on the payments tab, not invoices
  });
}

// --- Invoice, destination and pending-balance behaviour ---

final invoiceTenancy = {
  ...tenancy,
  'summary': {
    ...tenancy['summary'] as Map<String, dynamic>,
    'remaining': 2200,
    'pending': 2200,
    'availableToSubmit': 0,
  },
  'invoices': [
    {
      'id': 'iv1',
      'period': 'December 2026',
      'status': 'pending',
      'issueDate': '2026-12-01',
      'dueDate': '2026-12-05',
      'totalAmount': 2200,
      'confirmedAmount': 0,
      'pendingAmount': 0,
      'remainingAmount': 2200,
      'notes': 'Water included',
      'items': [
        {'description': 'Monthly rent', 'amount': 2000},
        {'description': 'Water', 'amount': 200},
      ],
    },
    {
      'id': 'iv2',
      'period': 'November 2026',
      'status': 'overdue',
      'totalAmount': 2200,
      'confirmedAmount': 0,
      'pendingAmount': 0,
      'remainingAmount': 2200,
      'items': []
    },
    {
      'id': 'iv3',
      'period': 'October 2026',
      'status': 'paid',
      'totalAmount': 2200,
      'confirmedAmount': 2200,
      'pendingAmount': 0,
      'remainingAmount': 0,
      'items': []
    },
  ],
  'paymentDestinations': [
    {
      'type': 'manual',
      'provider': 'Airtel Money',
      'accountNumber': '0971112223',
      'accountName': 'Test Landlord',
      'instructions': 'Use your unit number as reference.'
    },
    {
      'type': 'automated',
      'provider': 'Auto Collect',
      'accountNumber': '',
      'accountName': '',
      'instructions': ''
    },
  ],
};

PamodziApp invoiceApp() {
  final client = MockClient((request) async {
    final path = request.url.path;
    final Object body = request.method == 'POST'
        ? {'paymentId': 'p3'}
        : path.endsWith('/me')
            ? profile
            : path.endsWith('/notifications')
                ? alerts
                : invoiceTenancy;
    return http.Response(jsonEncode(body), 200);
  });
  return PamodziApp(
      repo: TenantRepository(
          ApiService(baseUrl: 'https://test', client: client),
          MemoryStore()..value = 'token'));
}
