import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/models.dart';
import '../repositories/tenant_repository.dart';
import '../viewmodels/validators.dart';
import '../widgets/common.dart';

List<Widget> paymentList(Tenancy data, TenantRepository repo, String linkId, Future<void> Function(Widget) open) => [
      if (data.payments.isEmpty) const EmptyState(Icons.receipt_long, 'No payments yet.'),
      for (final p in data.payments)
        Card(
          child: ListTile(
            leading: Icon(p.confirmed ? Icons.check_circle : p.status == 'rejected' ? Icons.cancel : Icons.hourglass_top),
            title: Text('${p.period} · ${kwacha(p.amount)}'),
            subtitle: Text('${p.method} · ${p.statusLabel}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => open(PaymentDetail(tenant: data.tenant, payment: p, repo: repo, linkId: linkId, readOnly: data.readOnly)),
          ),
        ),
    ];

class PaymentDetail extends StatefulWidget {
  const PaymentDetail({super.key, required this.tenant, required this.payment, required this.repo, required this.linkId, required this.readOnly});
  final Tenant tenant;
  final Payment payment;
  final TenantRepository repo;
  final String linkId;
  final bool readOnly;
  @override
  State<PaymentDetail> createState() => _PaymentDetailState();
}

class _PaymentDetailState extends State<PaymentDetail> {
  XFile? proof;
  bool busy = false;

  Future<void> chooseProof() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file != null && mounted) setState(() => proof = file);
  }

  Future<void> uploadProof() async {
    if (proof == null || busy) return;
    setState(() => busy = true);
    try {
      await widget.repo.uploadPaymentProof(widget.linkId, widget.payment.id, await proof!.readAsBytes());
      if (mounted) {
        say(context, 'Payment proof uploaded.');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) say(context, '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> createReceipt() async {
    final p = widget.payment;
    final t = widget.tenant;
    final doc = pw.Document();
    doc.addPage(pw.Page(build: (context) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('PAMODZI PAYMENT RECEIPT', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 24),
        pw.Text('Payment confirmed', style: pw.TextStyle(fontSize: 14)),
        pw.SizedBox(height: 16),
        pw.Text('Tenant: ${t.name}'),
        pw.Text('Property: ${t.property}'),
        pw.Text('Unit: ${t.unit}'),
        pw.SizedBox(height: 12),
        pw.Text('Amount: ${kwacha(p.amount)}', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        pw.Text('Rent period: ${p.period}'),
        pw.Text('Payment method: ${p.method}'),
        pw.Text('Reference: ${p.reference}'),
        pw.Text('Date recorded: ${p.date}'),
        pw.SizedBox(height: 24),
        pw.Text('This receipt reflects a payment confirmed by the landlord.'),
      ],
    )));
    await Printing.layoutPdf(onLayout: (_) async => doc.save(), name: 'Pamodzi-receipt-${p.reference}.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final payment = widget.payment;
    return Scaffold(
      appBar: AppBar(title: Text(payment.confirmed ? 'Receipt' : 'Payment details')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(kwacha(payment.amount), textAlign: TextAlign.center, style: Theme.of(context).textTheme.displaySmall),
        Text(payment.statusLabel, textAlign: TextAlign.center),
        InfoRow('Tenant', widget.tenant.name),
        InfoRow('Unit', '${widget.tenant.unit} · ${widget.tenant.property}'),
        InfoRow('Rent month', payment.period),
        InfoRow('Method', payment.method),
        InfoRow('Date', payment.date),
        InfoRow('Reference', payment.reference),
        if (payment.rejectionReason.isNotEmpty) InfoRow('Reason for rejection', payment.rejectionReason),
        if (payment.proofUrl.isNotEmpty) const ListTile(leading: Icon(Icons.attach_file), title: Text('Payment proof attached')),
        if (!widget.readOnly && payment.status == 'pending' && payment.proofUrl.isEmpty) ...[
          const Divider(),
          const Text('Attach a screenshot or photo of your payment confirmation.'),
          OutlinedButton.icon(onPressed: busy ? null : chooseProof, icon: const Icon(Icons.image), label: Text(proof?.name ?? 'Choose payment proof')),
          if (proof != null) FilledButton(onPressed: busy ? null : uploadProof, child: Text(busy ? 'Uploading…' : 'Upload proof')),
        ],
        if (payment.confirmed) ...[
          const Divider(),
          FilledButton.icon(onPressed: createReceipt, icon: const Icon(Icons.picture_as_pdf), label: const Text('View / save PDF receipt')),
        ],
      ]),
    );
  }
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
    await send(() async {
      await widget.repo.submitPayment(widget.linkId, amount: value, method: method, period: period, transactionId: txn.text.trim());
    }, 'Submitted. Awaiting landlord confirmation. You can attach proof from the payment details.');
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
