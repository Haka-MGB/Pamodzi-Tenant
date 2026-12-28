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

Tone invoiceTone(Invoice iv) => iv.isPaid
    ? Tone.success
    : iv.isOverdue
        ? Tone.danger
        : iv.isCancelled
            ? Tone.neutral
            : Tone.warning;

IconData invoiceIcon(Invoice iv) => iv.isPaid
    ? Icons.check_circle
    : iv.isOverdue
        ? Icons.warning_amber
        : iv.isCancelled
            ? Icons.cancel_outlined
            : Icons.receipt_long;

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
  bool _showInvoices = false;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final hasInvoices = data.invoices.isNotEmpty;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Switch between payment submissions and landlord invoices
      if (hasInvoices) ...[
        Row(children: [
          Expanded(
            child: ChoiceChip(
              label: const Text('My submissions'),
              selected: !_showInvoices,
              onSelected: (_) => setState(() => _showInvoices = false),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ChoiceChip(
              label: const Text('Invoices'),
              selected: _showInvoices,
              onSelected: (_) => setState(() => _showInvoices = true),
            ),
          ),
        ]),
        const SizedBox(height: 10),
      ],

      if (_showInvoices) ...[
        for (final iv in data.invoices)
          _InvoiceRow(
            invoice: iv,
            onTap: () => widget.open(InvoiceDetailScreen(invoice: iv, data: data, repo: widget.repo, linkId: widget.linkId)),
          ),
        if (data.invoices.isEmpty) const EmptyState(Icons.receipt_long, 'No invoices issued yet.'),
      ] else ...[
        if (data.payments.isEmpty)
          const EmptyState(Icons.receipt_long, 'No payments yet.')
        else ...[
          FilterRow(options: statuses.keys.toList(), selected: filter, onSelected: (v) => setState(() => filter = v)),
          if (data.payments.where((p) => filter == 'All' || p.status == statuses[filter]).isEmpty)
            EmptyState(Icons.filter_list_off, 'No ${filter.toLowerCase()} payments.'),
          for (final p in data.payments.where((p) => filter == 'All' || p.status == statuses[filter]))
            PaymentRow(
              payment: p,
              onTap: () => widget.open(PaymentDetail(tenant: data.tenant, payment: p, repo: widget.repo, linkId: widget.linkId, readOnly: data.readOnly)),
            ),
        ],
      ],
    ]);
  }
}

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({required this.invoice, required this.onTap});
  final Invoice invoice;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => RowCard(
        icon: invoiceIcon(invoice),
        tone: invoiceTone(invoice),
        title: invoice.period,
        subtitle: invoice.dueDate.isEmpty ? 'Invoice' : 'Due ${invoice.dueDate}',
        badge: StatusBadge(invoice.statusLabel, invoiceTone(invoice)),
        end: kwacha(invoice.totalAmount),
        onTap: onTap,
      );
}

/// Full detail view for a single landlord invoice.
class InvoiceDetailScreen extends StatelessWidget {
  const InvoiceDetailScreen({super.key, required this.invoice, required this.data, required this.repo, required this.linkId});
  final Invoice invoice;
  final Tenancy data;
  final TenantRepository repo;
  final String linkId;

  @override
  Widget build(BuildContext context) {
    final iv = invoice;
    final canPay = !iv.isPaid && !iv.isCancelled && iv.remainingAmount > 0 && !data.readOnly;

    void pay() => Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => PayScreen(
              repo: repo,
              linkId: linkId,
              period: iv.period,
              suggested: iv.remainingAmount,
              invoiceId: iv.id,
              paymentDestinations: data.paymentDestinations,
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text('Invoice · ${iv.period}')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            IconChip(invoiceIcon(iv), tone: invoiceTone(iv)),
            const SizedBox(height: 12),
            Text(kwacha(iv.totalAmount), textAlign: TextAlign.center, style: Theme.of(context).textTheme.displaySmall),
            const SizedBox(height: 8),
            StatusBadge(iv.statusLabel, invoiceTone(iv)),
          ]),
        ),
        DetailCard([
          ('Period', iv.period),
          if (iv.issueDate.isNotEmpty) ('Issued', iv.issueDate),
          if (iv.dueDate.isNotEmpty) ('Due date', iv.dueDate),
          ('Total', kwacha(iv.totalAmount)),
          if (iv.confirmedAmount > 0) ('Confirmed paid', kwacha(iv.confirmedAmount)),
          if (iv.pendingAmount > 0) ('Pending confirmation', kwacha(iv.pendingAmount)),
          ('Still owing', kwacha(iv.remainingAmount)),
        ]),
        if (iv.items.isNotEmpty) ...[
          const SectionTitle('Charges'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: [
              for (var i = 0; i < iv.items.length; i++) ...[
                if (i > 0) const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(children: [
                    Expanded(child: Text(iv.items[i].description)),
                    Text(kwacha(iv.items[i].amount), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
                ),
              ],
            ]),
          ),
        ],
        if (iv.notes.isNotEmpty) Notice(iv.notes, tone: Tone.info),
        if (data.paymentDestinations.isNotEmpty) ...[
          const SectionTitle('Payment instructions'),
          for (final dest in data.paymentDestinations) _DestinationCard(dest: dest),
        ],
        if (canPay) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: pay,
            icon: const Icon(Icons.payments),
            label: Text('Submit payment · ${kwacha(iv.remainingAmount)}'),
          ),
        ],
      ]),
    );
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

/// Shown after the server accepts a payment record.
class PaymentSubmitted extends StatefulWidget {
  const PaymentSubmitted({
    super.key,
    required this.paymentId,
    required this.amount,
    required this.period,
    required this.method,
    required this.transactionId,
    required this.repo,
    required this.linkId,
  });
  final String paymentId, period, method, transactionId, linkId;
  final double amount;
  final TenantRepository repo;
  @override
  State<PaymentSubmitted> createState() => _PaymentSubmittedState();
}

class _PaymentSubmittedState extends State<PaymentSubmitted> {
  XFile? proof;
  bool busy = false;
  bool uploaded = false;

  Future<void> chooseProof() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file != null && mounted) setState(() => proof = file);
  }

  Future<void> uploadProof() async {
    if (proof == null || busy) return;
    setState(() => busy = true);
    try {
      await widget.repo.uploadPaymentProof(widget.linkId, widget.paymentId, await proof!.readAsBytes());
      if (mounted) setState(() { uploaded = true; busy = false; });
    } catch (e) {
      if (mounted) { say(context, '$e'); setState(() => busy = false); }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                IconChip(uploaded ? Icons.attach_file : Icons.check, tone: Tone.success),
                const SizedBox(height: 16),
                Text('Payment submitted', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                const Text('Waiting for your landlord to confirm it.', textAlign: TextAlign.center),
                const SizedBox(height: 20),
                DetailCard([
                  ('Amount', kwacha(widget.amount)),
                  ('Rent month', widget.period),
                  ('Method', widget.method),
                  if (widget.transactionId.isNotEmpty) ('Transaction ID', widget.transactionId),
                ]),
                const SizedBox(height: 4),
                // Allow proof upload directly from this confirmation screen.
                const SectionTitle('Attach payment proof (optional)'),
                const Text(
                  'A screenshot or photo of your payment confirmation helps your landlord verify faster.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                if (uploaded)
                  const Notice('Payment proof uploaded.', tone: Tone.success)
                else ...[
                  OutlinedButton.icon(
                    onPressed: busy ? null : chooseProof,
                    icon: const Icon(Icons.image),
                    label: Text(proof?.name ?? 'Choose a screenshot or photo'),
                  ),
                  if (proof != null) ...[
                    const SizedBox(height: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      onPressed: busy ? null : uploadProof,
                      child: Text(busy ? 'Uploading…' : 'Upload proof'),
                    ),
                  ],
                ],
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
  const PayScreen({
    super.key,
    required this.repo,
    required this.linkId,
    required this.period,
    required this.suggested,
    this.invoiceId,
    this.paymentDestinations = const [],
  });
  final TenantRepository repo;
  final String linkId, period;
  final double suggested;
  /// When paying against a specific invoice, include its ID.
  final String? invoiceId;
  /// Payment destinations configured by the landlord.
  final List<PaymentDestination> paymentDestinations;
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

  /// Returns the destination that matches the currently selected method, if one exists.
  PaymentDestination? get _matchingDestination {
    for (final dest in widget.paymentDestinations) {
      final p = dest.provider.toLowerCase();
      final m = method.toLowerCase();
      if (m.contains('airtel') && p.contains('airtel')) return dest;
      if (m.contains('mtn') && p.contains('mtn')) return dest;
      if ((m.contains('bank') || m.contains('deposit')) && p.contains('bank')) return dest;
      if (m.contains('cash') && p.contains('cash')) return dest;
    }
    return null;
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
    final transactionId = txn.text.trim();
    String? paymentId;
    await send(
      () async {
        paymentId = await widget.repo.submitPayment(
          widget.linkId,
          amount: value,
          method: method,
          period: period,
          transactionId: transactionId,
          invoiceId: widget.invoiceId,
        );
      },
      'Submitted.',
      onSuccess: () => Navigator.pushReplacement(
        context,
        MaterialPageRoute<bool>(
          builder: (_) => PaymentSubmitted(
            paymentId: paymentId ?? '',
            amount: value,
            period: period,
            method: method,
            transactionId: transactionId,
            repo: widget.repo,
            linkId: widget.linkId,
          ),
        ),
        result: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final periods = {widget.period, for (var i = -3; i <= 1; i++) periodOf(DateTime(now.year, now.month + i))};
    final dest = _matchingDestination;
    final hasDestinations = widget.paymentDestinations.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Submit a payment')),
      body: Form(
        key: form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          // Payment destination: show instructions if the landlord has configured them.
          if (hasDestinations) ...[
            const SectionTitle('Where to send the money'),
            if (dest != null)
              _DestinationCard(dest: dest)
            else
              for (final d in widget.paymentDestinations) _DestinationCard(dest: d),
            const SizedBox(height: 4),
          ],
          Notice(hasDestinations
              ? 'Send payment to the details above, then record it here.'
              : 'Pay your landlord first, then record it here. This app does not move money.'),
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
            value: period,
            decoration: const InputDecoration(labelText: 'Rent month'),
            items: [for (final m in periods) DropdownMenuItem(value: m, child: Text(m))],
            onChanged: (v) => setState(() => period = v!),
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
            onChanged: (v) => setState(() => method = v!),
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

/// A card showing where and how to send a payment.
class _DestinationCard extends StatelessWidget {
  const _DestinationCard({required this.dest});
  final PaymentDestination dest;

  @override
  Widget build(BuildContext context) {
    if (dest.type == 'automated') {
      // Platform-collected: do not show manual instructions.
      return Notice('Payment for ${dest.provider} is collected automatically. No manual transfer is needed.', tone: Tone.info);
    }
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.account_balance_wallet_outlined, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(dest.provider.isEmpty ? dest.type : dest.provider, style: Theme.of(context).textTheme.titleMedium)),
        ]),
        if (dest.accountNumber.isNotEmpty) ...[
          const SizedBox(height: 8),
          SelectableText(dest.accountNumber, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
        ],
        if (dest.accountName.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(dest.accountName, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
        if (dest.instructions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(dest.instructions),
        ],
      ]),
    );
  }
}
