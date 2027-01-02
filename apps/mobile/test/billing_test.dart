import 'package:dayflow/core/api/api_errors.dart';
import 'package:dayflow/core/api/api_exception.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/admin/admin_billing.dart';
import 'package:dayflow/features/admin/admin_console_screen.dart';
import 'package:dayflow/features/members/members_providers.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi implements BillingApi {
  _FakeApi({this.off = false, this.paid = false});

  final bool off;
  bool paid;
  bool trial = false;
  final calls = <String>[];
  final invoices = <Map<String, dynamic>>[];

  Map<String, dynamic> _invoice(int seats, String interval, int amount) {
    final invoice = {
      'id': 'i${invoices.length}', 'number': 'INV-000${invoices.length + 1}', 'status': 'pending', 'seats': seats, //
      'interval': interval, 'amountMinor': amount, 'currency': 'USD', 'createdAt': '2026-09-01T10:00:00Z',
    };
    invoices.add(invoice);
    return invoice;
  }

  @override
  Future<BillingOverview?> overview() async => BillingOverview.fromJson(off
      ? {'mode': 'off'}
      : {
          'mode': 'demo', 'plan': paid || trial ? 'pro' : 'free', 'trial': trial, 'interval': paid ? 'year' : null, //
          'periodEnd': paid || trial ? '2027-09-01T10:00:00Z' : null,
          'seats': {'used': 3, 'limit': paid ? 5 : trial ? null : 3},
          'boards': {'used': 2, 'limit': paid || trial ? null : 5},
          'trialDays': 14, 'trialAvailable': !paid && !trial, 'currency': 'USD',
          'prices': {'month': 900, 'year': 9000}, 'invoices': invoices,
        });
  @override
  Future<void> startTrial() async => trial = true;
  @override
  Future<BillingInvoice> checkout(int seats, String interval) async {
    calls.add('checkout $seats $interval');
    return BillingInvoice.fromJson(_invoice(seats, interval, seats * 9000));
  }

  @override
  Future<BillingInvoice> addSeats(int total) async {
    calls.add('seats $total');
    return BillingInvoice.fromJson(_invoice(total, 'year', 4500));
  }

  @override
  Future<void> payDemo(String invoiceId) async {
    calls.add('pay $invoiceId');
    paid = true;
    invoices.last['status'] = 'paid';
  }
}

Future<void> _pump(WidgetTester tester, _FakeApi api, {String? section = 'billing', Size size = const Size(1200, 1000), double scale = 1, bool admin = true}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [billingApiProvider.overrideWithValue(api), canManageMembersProvider.overrideWithValue(admin)],
    child: MaterialApp(
      theme: dayflowLightTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      home: AdminConsoleScreen(section: section),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the section exists only where billing is on', (tester) async {
    await _pump(tester, _FakeApi(), section: null, size: const Size(390, 1000));
    expect(find.byKey(const ValueKey('admin-nav-billing')), findsOneWidget);
    await _pump(tester, _FakeApi(off: true), section: null, size: const Size(390, 1000));
    expect(find.byKey(const ValueKey('admin-nav-billing')), findsNothing);
  });

  testWidgets('fits phones and 200% text', (tester) async {
    for (final paid in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        await _pump(tester, _FakeApi(paid: paid), size: const Size(390, 800), scale: scale);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const ValueKey('billing-checkout')));
        await tester.tap(find.byKey(const ValueKey('billing-checkout')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('upgrading shows the total, then the demo payment', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api);
    expect(find.text('3 of 3'), findsOneWidget);
    expect(find.textContaining('no money is taken'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('billing-checkout')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('billing-seats')), '2');
    await tester.pumpAndSettle();
    expect(find.text('Enter a number from 3 to 1000'), findsOneWidget);
    expect(tester.widget<TextButton>(find.byKey(const ValueKey('billing-continue'))).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('billing-seats')), '5');
    await tester.tap(find.byKey(const ValueKey('billing-year')));
    await tester.pumpAndSettle();
    expect(find.text(r'Total: $450.00'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('billing-continue')));
    await tester.pumpAndSettle();
    expect(find.text(r'Pay $450.00?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-action')));
    await tester.pumpAndSettle();
    expect(api.calls, ['checkout 5 year', 'pay i0']);
    expect(find.text('3 of 5'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a cancelled payment leaves an invoice to pay later', (tester) async {
    final api = _FakeApi(paid: true);
    await _pump(tester, api);
    await tester.tap(find.byKey(const ValueKey('billing-add-seats')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('billing-continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.calls, ['seats 6']);
    expect(find.text('Pay (demo)'), findsOneWidget);
  });

  testWidgets('starting the trial lifts the limits', (tester) async {
    await _pump(tester, _FakeApi());
    await tester.tap(find.byKey(const ValueKey('billing-trial')));
    await tester.pumpAndSettle();
    expect(find.text('3, unlimited'), findsOneWidget);
    expect(find.byKey(const ValueKey('billing-trial')), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  test('plan limits are explained in the reader\'s language', () {
    final l10n = lookupAppLocalizations(const Locale('es'));
    const error = ApiException('x', statusCode: 402, data: {'code': 'plan_limit_seats', 'limit': 3});
    expect(localizeApiError(l10n, error), contains('3 plazas'));
  });
}
