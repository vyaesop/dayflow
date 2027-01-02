import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../board/column_types/money_types.dart';
import 'admin_common.dart';

typedef PlanUsage = ({int used, int? limit});

class BillingInvoice {
  const BillingInvoice({
    required this.id,
    required this.number,
    required this.paid,
    required this.seats,
    required this.interval,
    required this.amountMinor,
    required this.currency,
    required this.createdAt,
  });

  final String id;
  final String number;
  final bool paid;
  final int seats;
  final String interval;
  final int amountMinor;
  final String currency;
  final DateTime createdAt;

  factory BillingInvoice.fromJson(Map<String, dynamic> json) => BillingInvoice(
        id: json['id'] as String,
        number: json['number'] as String,
        paid: json['status'] == 'paid',
        seats: (json['seats'] as num).toInt(),
        interval: json['interval'] as String,
        amountMinor: (json['amountMinor'] as num).toInt(),
        currency: json['currency'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      );
}

/// `GET /v1/billing` where billing is on (`docs/api/billing.md`).
class BillingOverview {
  const BillingOverview({
    required this.demo,
    required this.pro,
    required this.trial,
    this.interval,
    this.periodEnd,
    required this.seats,
    required this.boards,
    required this.trialDays,
    required this.trialAvailable,
    required this.currency,
    required this.prices,
    required this.invoices,
  });

  /// Checkout takes no money.
  final bool demo;
  final bool pro;
  final bool trial;
  final String? interval;
  final DateTime? periodEnd;
  final PlanUsage seats;
  final PlanUsage boards;
  final int trialDays;
  final bool trialAvailable;
  final String currency;

  /// Per seat in minor units, by `month` and `year`.
  final Map<String, int> prices;
  final List<BillingInvoice> invoices;

  bool get paid => pro && !trial;

  /// Null where the server has billing switched off.
  static BillingOverview? fromJson(Map<String, dynamic> json) {
    if (json['mode'] == 'off') return null;
    PlanUsage usage(String key) {
      final u = json[key] as Map<String, dynamic>;
      return (used: (u['used'] as num).toInt(), limit: (u['limit'] as num?)?.toInt());
    }

    final end = json['periodEnd'] as String?;
    return BillingOverview(
      demo: json['mode'] == 'demo',
      pro: json['plan'] == 'pro',
      trial: json['trial'] as bool? ?? false,
      interval: json['interval'] as String?,
      periodEnd: end == null ? null : DateTime.parse(end).toLocal(),
      seats: usage('seats'),
      boards: usage('boards'),
      trialDays: (json['trialDays'] as num).toInt(),
      trialAvailable: json['trialAvailable'] as bool? ?? false,
      currency: json['currency'] as String,
      prices: (json['prices'] as Map<String, dynamic>).map((k, v) => MapEntry(k, (v as num).toInt())),
      invoices: [for (final i in json['invoices'] as List<dynamic>) BillingInvoice.fromJson(i as Map<String, dynamic>)],
    );
  }
}

class BillingApi {
  const BillingApi();

  ApiClient get _api => ApiClient.instance;

  Future<BillingOverview?> overview() async => BillingOverview.fromJson(await _api.get('/billing'));
  Future<void> startTrial() => _api.post('/billing/trial');
  Future<BillingInvoice> checkout(int seats, String interval) async =>
      BillingInvoice.fromJson(await _api.post('/billing/checkout', body: {'seats': seats, 'interval': interval}));
  Future<BillingInvoice> addSeats(int total) async => BillingInvoice.fromJson(await _api.post('/billing/seats', body: {'seats': total}));
  Future<void> payDemo(String invoiceId) => _api.post('/billing/invoices/$invoiceId/pay-demo');
}

final billingApiProvider = Provider<BillingApi>((ref) => const BillingApi());

/// Null where billing is off. Admins only.
final billingProvider = FutureProvider.autoDispose<BillingOverview?>((ref) => ref.watch(billingApiProvider).overview());

const _maxSeats = 1000;

/// An amount in the currency's minor units, as money.
String formatMinor(BuildContext context, int minor, String currency) {
  final digits = NumberFormat.simpleCurrency(name: currency).decimalDigits ?? 2;
  final units = BigInt.from(minor) * BigInt.from(10).pow(6 - digits);
  return formatMoney(formatMoneyUnits(units, digits), currency, decimals: digits, locale: context.localeTag);
}

class AdminBillingSection extends ConsumerStatefulWidget {
  const AdminBillingSection({super.key});

  @override
  ConsumerState<AdminBillingSection> createState() => _AdminBillingSectionState();
}

class _AdminBillingSectionState extends ConsumerState<AdminBillingSection> {
  bool _busy = false;

  Future<void> _run(Future<bool> Function() action) async {
    setState(() => _busy = true);
    try {
      if (await action() && mounted) showDfToast(context, context.l10n.billPaidToast);
    } catch (e) {
      if (mounted) showAdminError(context, e);
    }
    ref.invalidate(billingProvider);
    if (mounted) setState(() => _busy = false);
  }

  Future<bool> _pay(BillingInvoice invoice) async {
    final l10n = context.l10n;
    final ok = await confirmAdmin(
      context,
      title: l10n.billPayTitle(formatMinor(context, invoice.amountMinor, invoice.currency)),
      body: '${invoice.number} · ${l10n.billInvoiceSeats(invoice.seats)} · ${_interval(l10n, invoice.interval)}\n\n${l10n.billDemoNotice}',
      action: l10n.billPayDemo,
      danger: false,
    );
    if (!ok) return false;
    await ref.read(billingApiProvider).payDemo(invoice.id);
    return true;
  }

  Future<void> _checkout(BillingOverview plan, {required bool addSeats}) async {
    final order = await showDialog<({int seats, String interval})>(
      context: context,
      builder: (_) => _OrderDialog(plan: plan, addSeats: addSeats),
    );
    if (order == null || !mounted) return;
    await _run(() async {
      final api = ref.read(billingApiProvider);
      final invoice = addSeats ? await api.addSeats(order.seats) : await api.checkout(order.seats, order.interval);
      return mounted && await _pay(invoice);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(DfSpacing.md),
      child: adminAsync(
        context,
        ref.watch(billingProvider),
        retry: () => ref.invalidate(billingProvider),
        data: (plan) => plan == null
            ? const SizedBox.shrink()
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (plan.demo)
                  Padding(
                    padding: const EdgeInsets.only(bottom: DfSpacing.md),
                    child: Row(children: [
                      const Icon(Icons.info_outline_rounded, size: 18, color: DfColors.accentAmber),
                      const SizedBox(width: DfSpacing.xs),
                      Expanded(child: Text(l10n.billDemoNotice, style: text.bodySmall)),
                    ]),
                  ),
                AdminCard(
                  title: l10n.billCurrentPlan,
                  subtitle: plan.pro && plan.periodEnd != null ? l10n.billEnds(DfFormat.date(context, plan.periodEnd!)) : null,
                  trailing: AdminBadge(
                    label: plan.trial
                        ? l10n.billPlanTrial
                        : plan.pro
                            ? l10n.billPlanPro
                            : l10n.billPlanFree,
                    color: plan.pro ? DfColors.primary : DfColors.textSecondary,
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _Usage(label: l10n.billSeats, usage: plan.seats),
                    Text(l10n.billSeatsNote, style: text.bodySmall),
                    const SizedBox(height: DfSpacing.sm),
                    _Usage(label: context.term.board.manyCap, usage: plan.boards),
                    const SizedBox(height: DfSpacing.md),
                    Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xs, children: [
                      DfButton(
                        key: const ValueKey('billing-checkout'),
                        label: plan.paid ? l10n.billRenew : l10n.billUpgrade,
                        expand: false,
                        onPressed: _busy ? null : () => _checkout(plan, addSeats: false),
                      ),
                      if (plan.paid)
                        DfButton(
                          key: const ValueKey('billing-add-seats'),
                          label: l10n.billAddSeats,
                          variant: DfButtonVariant.tonal,
                          expand: false,
                          onPressed: _busy ? null : () => _checkout(plan, addSeats: true),
                        ),
                      if (plan.trialAvailable)
                        DfButton(
                          key: const ValueKey('billing-trial'),
                          label: l10n.billStartTrial(plan.trialDays),
                          variant: DfButtonVariant.tonal,
                          expand: false,
                          onPressed: _busy
                              ? null
                              : () => _run(() async {
                                    await ref.read(billingApiProvider).startTrial();
                                    return true;
                                  }),
                        ),
                    ]),
                  ]),
                ),
                AdminCard(
                  title: l10n.billInvoices,
                  child: plan.invoices.isEmpty
                      ? Text(l10n.billNoInvoices, style: text.bodySmall)
                      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          for (final i in plan.invoices)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: DfSpacing.xs),
                              child: Row(children: [
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text('${i.number} · ${formatMinor(context, i.amountMinor, i.currency)}', style: text.titleSmall),
                                    Text(
                                      '${DfFormat.date(context, i.createdAt)} · ${l10n.billInvoiceSeats(i.seats)} · ${_interval(l10n, i.interval)}',
                                      style: text.bodySmall,
                                    ),
                                  ]),
                                ),
                                if (i.paid)
                                  AdminBadge(label: l10n.billPaid, color: DfColors.success)
                                else if (plan.demo)
                                  TextButton(onPressed: _busy ? null : () => _run(() => _pay(i)), child: Text(l10n.billPayDemo))
                                else
                                  AdminBadge(label: l10n.billPending, color: DfColors.accentAmber),
                              ]),
                            ),
                        ]),
                ),
              ]),
      ),
    );
  }
}

String _interval(AppLocalizations l10n, String interval) => interval == 'year' ? l10n.billYearly : l10n.billMonthly;

class _Usage extends StatelessWidget {
  const _Usage({required this.label, required this.usage});

  final String label;
  final PlanUsage usage;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final used = DfFormat.number(context, usage.used);
    final limit = usage.limit;
    final full = limit != null && usage.used >= limit;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(alignment: WrapAlignment.spaceBetween, spacing: DfSpacing.sm, children: [
        Text(label),
        Text(limit == null ? l10n.billUnlimited(used) : l10n.billOfLimit(used, DfFormat.number(context, limit))),
      ]),
      if (limit != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: DfSpacing.xs),
          child: LinearProgressIndicator(
            value: limit == 0 ? 1 : (usage.used / limit).clamp(0, 1).toDouble(),
            color: full ? DfColors.accentAmber : DfColors.primary,
          ),
        ),
    ]);
  }
}

class _OrderDialog extends StatefulWidget {
  const _OrderDialog({required this.plan, required this.addSeats});

  final BillingOverview plan;
  final bool addSeats;

  @override
  State<_OrderDialog> createState() => _OrderDialogState();
}

class _OrderDialogState extends State<_OrderDialog> {
  late final _plan = widget.plan;

  /// Renewing keeps the paid seats; the server refuses anything else.
  late final bool _fixed = _plan.paid && !widget.addSeats;
  late final int _min = widget.addSeats ? _plan.seats.limit! + 1 : (_plan.seats.used < 1 ? 1 : _plan.seats.used);
  late final _seats = TextEditingController(text: '${_fixed ? _plan.seats.limit : _min}');
  late String _interval0 = _plan.interval ?? 'month';

  @override
  void dispose() {
    _seats.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final seats = int.tryParse(_seats.text);
    final valid = seats != null && (_fixed || (seats >= _min && seats <= _maxSeats));
    return AlertDialog(
      scrollable: true,
      title: Text(widget.addSeats
          ? l10n.billAddSeats
          : _plan.paid
              ? l10n.billRenew
              : l10n.billUpgrade),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!widget.addSeats)
          RadioGroup<String>(
            groupValue: _interval0,
            onChanged: (v) => setState(() => _interval0 = v!),
            child: Column(children: [
              for (final interval in const ['month', 'year'])
                RadioListTile<String>(
                  key: ValueKey('billing-$interval'),
                  contentPadding: EdgeInsets.zero,
                  value: interval,
                  title: Text(_interval(l10n, interval)),
                  subtitle: Text(l10n.billPerSeat(formatMinor(context, _plan.prices[interval]!, _plan.currency))),
                ),
            ]),
          ),
        TextField(
          key: const ValueKey('billing-seats'),
          controller: _seats,
          enabled: !_fixed,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
          decoration: InputDecoration(
            labelText: widget.addSeats ? l10n.billNewTotal : l10n.billSeats,
            errorText: valid ? null : l10n.billSeatsRange(_min, _maxSeats),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: DfSpacing.md),
        if (widget.addSeats)
          Text(l10n.billProrated, style: text.bodySmall)
        else if (valid)
          Text(
            l10n.billTotal(formatMinor(context, seats * _plan.prices[_interval0]!, _plan.currency)),
            key: const ValueKey('billing-total'),
            style: text.titleMedium,
          ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        TextButton(
          key: const ValueKey('billing-continue'),
          onPressed: valid ? () => Navigator.pop(context, (seats: seats, interval: _interval0)) : null,
          child: Text(l10n.billContinue),
        ),
      ],
    );
  }
}
