import 'package:flutter/material.dart';
import '../models/models.dart';
import '../repositories/tenant_repository.dart';
import '../viewmodels/validators.dart';
import '../widgets/common.dart';

List<Widget> paymentList(Tenancy data, Future<void> Function(Widget) open) => [
      if (data.payments.isEmpty) const EmptyState(Icons.receipt_long, 'No payments yet.'),
      for (final p in data.payments)
        Card(
          child: ListTile(
            leading: Icon(p.confirmed ? Icons.check_circle : Icons.hourglass_top),
            title: Text('${p.period} · ${kwacha(p.amount)}'),
            subtitle: Text('${p.method} · ${p.statusLabel}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => open(PaymentDetail(tenant: data.tenant, payment: p)),
          ),
        ),
    ];

class PaymentDetail extends StatelessWidget {
  const PaymentDetail({super.key, required this.tenant, required this.payment});
  final Tenant tenant;
  final Payment payment;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(payment.confirmed ? 'Receipt' : 'Payment (not a receipt)')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text(kwacha(payment.amount), textAlign: TextAlign.center, style: Theme.of(context).textTheme.displaySmall),
          Text(payment.statusLabel, textAlign: TextAlign.center),
          InfoRow('Tenant', tenant.name),
          InfoRow('Unit', '${tenant.unit} · ${tenant.property}'),
          InfoRow('Rent month', payment.period),
          InfoRow('Method', payment.method),
          InfoRow('Date', payment.date),
          InfoRow('Reference', payment.reference),
        ]),
      );
}

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
String periodOf(DateTime d) => '${_months[d.month - 1]} ${d.year}';

class PayScreen extends StatefulWidget {
  const PayScreen({super.key, required this.repo, required this.linkId, required this.period, required this.suggested});
  final TenantRepository repo;
  final String linkId, period;
  final double suggested;
  @override
  State<PayScreen> createState() => _PayState();
}

class _PayState extends State<PayScreen> with Submits {
  final form = GlobalKey<FormState>();
  late final amount = TextEditingController(text: widget.suggested > 0 ? widget.suggested.toStringAsFixed(2) : '');
  final txn = TextEditingController();
  String method = 'Airtel Money';
  late String period = widget.period;

  @override
  void dispose() {
    amount.dispose();
    txn.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    final value = parseAmount(amount.text)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Submit this payment?'),
        content: Text('${kwacha(value)} for $period by $method'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Go back')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Submit')),
        ],
      ),
    );
    if (ok != true) return;
    await send(() => widget.repo.submitPayment(widget.linkId, amount: value, method: method, period: period, transactionId: txn.text.trim()),
        'Submitted. Awaiting landlord confirmation.');
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final periods = {widget.period, for (var i = -3; i <= 1; i++) periodOf(DateTime(now.year, now.month + i))};
    return Scaffold(
      appBar: AppBar(title: const Text('Submit a payment')),
      body: Form(
        key: form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Pay your landlord first, then record it here. This app does not move money.'),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: period,
            decoration: const InputDecoration(labelText: 'Rent month'),
            items: [for (final m in periods) DropdownMenuItem(value: m, child: Text(m))],
            onChanged: (v) => period = v!,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Amount (K), full or part'),
            validator: (v) => parseAmount(v ?? '') == null ? 'Enter a valid amount' : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: method,
            decoration: const InputDecoration(labelText: 'Method'),
            items: [for (final m in ['Airtel Money', 'MTN MoMo', 'Bank Transfer', 'Direct Deposit', 'Cash']) DropdownMenuItem(value: m, child: Text(m))],
            onChanged: (v) => method = v!,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: txn,
            decoration: const InputDecoration(labelText: 'Transaction ID (optional for cash)'),
            validator: (v) => validTransactionId(v ?? '', method) ? null : 'Enter the ID from your receipt or SMS',
          ),
          const SizedBox(height: 16),
          SubmitButton(busy: busy, label: 'Submit for confirmation', onPressed: submit),
        ]),
      ),
    );
  }
}
