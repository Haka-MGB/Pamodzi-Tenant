import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/models.dart';
import '../repositories/tenant_repository.dart';
import '../viewmodels/validators.dart';
import '../widgets/common.dart';

Tone paymentTone(Payment p) => p.confirmed ? Tone.success : p.status == 'rejected' ? Tone.danger : Tone.warning;
IconData paymentIcon(Payment p) => p.confirmed ? Icons.check_circle : p.status == 'rejected' ? Icons.cancel : Icons.hourglass_top;

class PaymentRow extends StatelessWidget {
  const PaymentRow({super.key, required this.payment, required this.onTap});
  final Payment payment;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => RowCard(
        icon: paymentIcon(payment),
        tone: paymentTone(payment),
        title: payment.period,
        subtitle: [payment.method, payment.date].where((v) => v.isNotEmpty).join(' · '),
        badge: StatusBadge(payment.statusLabel, paymentTone(payment)),
        end: kwacha(payment.amount),
        onTap: onTap,
      );
}

class PaymentsTab extends StatefulWidget {
  const PaymentsTab({super.key, required this.data, required this.repo, required this.linkId, required this.open});
  final Tenancy data;
  final TenantRepository repo;
  final String linkId;
  final Future<void> Function(Widget) open;
  @override
  State<PaymentsTab> createState() => _PaymentsState();
}

class _PaymentsState extends State<PaymentsTab> {
  static const statuses = {'All': '', 'Confirmed': 'paid', 'Pending': 'pending', 'Rejected': 'rejected'};
  String filter = 'All';

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final shown = data.payments.where((p) => filter == 'All' || p.status == statuses[filter]).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (data.payments.isEmpty)
        const EmptyState(Icons.receipt_long, 'No payments yet.')
      else ...[
        FilterRow(options: statuses.keys.toList(), selected: filter, onSelected: (v) => setState(() => filter = v)),
        if (shown.isEmpty) EmptyState(Icons.filter_list_off, 'No ${filter.toLowerCase()} payments.'),
        for (final p in shown)
          PaymentRow(
            payment: p,
            onTap: () => widget.open(PaymentDetail(tenant: data.tenant, payment: p, repo: widget.repo, linkId: widget.linkId, readOnly: data.readOnly)),
          ),
      ],
    ]);
  }
}

/// Confirmed payments only, each of which has a receipt.
class ReceiptsScreen extends StatelessWidget {
  const ReceiptsScreen({super.key, required this.data, required this.repo, required this.linkId});
  final Tenancy data;
  final TenantRepository repo;
  final String linkId;
  @override
  Widget build(BuildContext context) {
    final paid = data.payments.where((p) => p.confirmed).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Receipts')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (paid.isEmpty) const EmptyState(Icons.receipt_long, 'A receipt appears here once your landlord confirms a payment.'),
        for (final p in paid)
          PaymentRow(
            payment: p,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(
                builder: (_) => PaymentDetail(tenant: data.tenant, payment: p, repo: repo, linkId: linkId, readOnly: data.readOnly))),
          ),
      ]),
    );
  }
}

/// Shown after the server accepts a payment record. It is not yet confirmed.
class PaymentSubmitted extends StatelessWidget {
  const PaymentSubmitted({super.key, required this.amount, required this.period, required this.method, required this.transactionId});
  final double amount;
  final String period, method, transactionId;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                const IconChip(Icons.check, tone: Tone.success),
                const SizedBox(height: 16),
                Text('Payment submitted', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                const Text('Waiting for your landlord to confirm it.', textAlign: TextAlign.center),
                const SizedBox(height: 20),
                DetailCard([
                  ('Amount', kwacha(amount)),
                  ('Rent month', period),
                  ('Method', method),
                  if (transactionId.isNotEmpty) ('Transaction ID', transactionId),
                ]),
                const Text('You can attach proof from the payment details.', textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ]),
            ),
          ),
        ),
      );
}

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
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            IconChip(paymentIcon(payment), tone: paymentTone(payment)),
            const SizedBox(height: 12),
            Text(kwacha(payment.amount), textAlign: TextAlign.center, style: Theme.of(context).textTheme.displaySmall),
            const SizedBox(height: 8),
            StatusBadge(payment.statusLabel, paymentTone(payment)),
          ]),
        ),
        if (payment.rejectionReason.isNotEmpty) Notice('Rejected: ${payment.rejectionReason}', tone: Tone.danger),
        DetailCard([
          ('Tenant', widget.tenant.name),
          ('Unit', '${widget.tenant.unit} · ${widget.tenant.property}'),
          ('Rent month', payment.period),
          ('Method', payment.method),
          ('Date', payment.date),
          ('Reference', payment.reference),
        ]),
        if (payment.proofUrl.isNotEmpty) const RowCard(icon: Icons.attach_file, title: 'Payment proof attached'),
        if (!widget.readOnly && payment.status == 'pending' && payment.proofUrl.isEmpty) ...[
          const SectionTitle('Payment proof'),
          const Text('Attach a screenshot or photo of your payment confirmation.'),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: busy ? null : chooseProof, icon: const Icon(Icons.image), label: Text(proof?.name ?? 'Choose payment proof')),
          if (proof != null) ...[
            const SizedBox(height: 10),
            FilledButton(onPressed: busy ? null : uploadProof, child: Text(busy ? 'Uploading…' : 'Upload proof')),
          ],
        ],
        if (payment.confirmed) ...[
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: createReceipt, icon: const Icon(Icons.picture_as_pdf), label: const Text('View / save PDF receipt')),
        ],
      ]),
    );
  }
}

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
String periodOf(DateTime d) => '${_months[d.month - 1]} ${d.year}';

class PayScreen extends StatefulWidget {
  const PayScreen({super.key, required this.repo, required this.linkId, required this.period, required this.suggested, this.invoice, this.destination});
  final TenantRepository repo;
  final String linkId, period;
  final double suggested;
  final RentInvoice? invoice;
  final PaymentDestination? destination;
  @override
  State<PayScreen> createState() => _PayState();
}

class _PayState extends State<PayScreen> with Submits {
  final form = GlobalKey<FormState>();
  final txn = TextEditingController();
  String method = 'Airtel Money';

  @override
  void dispose() {
    txn.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final invoice = widget.invoice;
    if (invoice == null || invoice.remainingMinor <= 0 || !form.currentState!.validate()) return;
    final transactionId = txn.text.trim();
    final amountMinor = invoice.remainingMinor;
    final value = amountMinor / 100;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Submit this payment?'),
        content: Text('${kwacha(value)} for ${invoice.period} by $method'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Go back')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Submit')),
        ],
      ),
    );
    if (confirmed != true) return;
    await send(
      () async {
        await widget.repo.submitInvoicePayment(widget.linkId, invoiceId: invoice.id,
          amountMinor: amountMinor, method: method, transactionReference: transactionId);
      },
      'Submitted.',
      onSuccess: () => Navigator.pushReplacement(
        context,
        MaterialPageRoute<bool>(builder: (_) => PaymentSubmitted(
          amount: value, period: invoice.period, method: method, transactionId: transactionId)),
        result: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final invoice = widget.invoice;
    final destination = widget.destination;
    if (invoice == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Payment')),
        body: const Padding(
          padding: EdgeInsets.all(20),
          child: Notice('Your landlord has not issued an invoice yet. You can view previous payment records while you wait.'),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Pay invoice')),
      body: Form(
        key: form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('AMOUNT DUE', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1)),
            const SizedBox(height: 6),
            Text(kwacha(invoice.remaining), style: Theme.of(context).textTheme.displaySmall),
            Text(invoice.period, style: Theme.of(context).textTheme.bodyMedium),
            const Divider(height: 24),
            for (final item in invoice.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Expanded(child: Text(item.description)),
                  Text(kwacha(item.amountMinor / 100), style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
              ),
            const Divider(height: 24),
            Row(children: [
              const Expanded(child: Text('Invoice total')),
              Text(kwacha(invoice.total), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
            if (invoice.confirmedMinor > 0) Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Confirmed payments: ${kwacha(invoice.confirmedMinor / 100)}'),
            ),
            if (invoice.pendingMinor > 0) Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Pending confirmation: ${kwacha(invoice.pendingMinor / 100)}'),
            ),
          ])),
          const SizedBox(height: 12),
          if (destination == null || !destination.configured)
            const Notice('Your landlord has not added payment instructions yet. Contact them before sending money.', tone: Tone.warning)
          else
            AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionTitle('Pay your landlord'),
              Text(destination.provider, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(destination.accountName),
              SelectableText(destination.accountNumber, style: Theme.of(context).textTheme.titleLarge),
              if (destination.instructions.isNotEmpty) Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(destination.instructions),
              ),
            ])),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: method,
            decoration: const InputDecoration(labelText: 'Payment method'),
            items: [for (final m in ['Airtel Money', 'MTN MoMo', 'Zamtel Kwacha', 'Bank Transfer', 'Direct Deposit', 'Cash']) DropdownMenuItem(value: m, child: Text(m))],
            onChanged: (v) => setState(() => method = v!),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: txn,
            decoration: const InputDecoration(labelText: 'Transaction reference'),
            validator: (v) => method == 'Cash' || validTransactionId(v ?? '', method) ? null : 'Enter the reference from your payment confirmation',
          ),
          const SizedBox(height: 16),
          SubmitButton(busy: busy, label: 'Submit payment for confirmation',
            onPressed: destination == null || !destination.configured || invoice.remainingMinor <= 0 ? null : submit),
        ]),
      ),
    );
  }
}
