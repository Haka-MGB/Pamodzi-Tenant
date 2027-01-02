import 'package:flutter/material.dart';
import '../models/models.dart';
import '../repositories/tenant_repository.dart';
import '../widgets/common.dart';
import 'lease_screen.dart';
import 'maintenance.dart';
import 'payments.dart';

class Dashboard extends StatelessWidget {
  const Dashboard(
      {super.key,
      required this.data,
      required this.repo,
      required this.linkId,
      required this.open,
      required this.goTo});
  final Tenancy data;
  final TenantRepository repo;
  final String linkId;
  final Future<void> Function(Widget) open;
  final void Function(int) goTo;

  String get greeting {
    final hour = DateTime.now().hour;
    return hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = data.tenant;
    final s = data.summary;
    final rejected = data.payments.where((p) => p.status == 'rejected').length;
    final latestIssue =
        data.issues.where((i) => i.status != 'resolved').firstOrNull;
    PaymentDetail detail(Payment p) => PaymentDetail(
        tenant: t,
        payment: p,
        repo: repo,
        linkId: linkId,
        readOnly: data.readOnly);
    void push(Widget screen) => Navigator.push(
        context, MaterialPageRoute<void>(builder: (_) => screen));
    void pay() {
      final sum = s!;
      // When pending submissions already cover the balance, avoid a duplicate.
      if (sum.remaining <= 0 || (sum.remaining > 0 && sum.availableToSubmit <= 0 && sum.pending > 0)) {
        goTo(1);
        return;
      }
      // If this period has an issued invoice, attach the payment to that invoice
      // so the server reconciles it against the itemised balance.
      final invoice = data.invoices.where((item) =>
          item.period == sum.period && !item.isCancelled).firstOrNull;
      open(PayScreen(
        repo: repo,
        linkId: linkId,
        period: sum.period,
        suggested: sum.availableToSubmit > 0 ? sum.availableToSubmit : sum.remaining,
        invoiceId: invoice?.id,
        paymentDestinations: data.paymentDestinations,
      ));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(greeting,
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
      Text(t.name, style: theme.textTheme.headlineSmall),
      const SizedBox(height: 4),
      Row(children: [
        Icon(Icons.location_on_outlined,
            size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 4),
        Expanded(child: Text('${t.unit} · ${t.property}')),
      ]),
      const SizedBox(height: 14),
      if (s == null)
        const Notice('This tenancy has ended. You can view old records only.',
            tone: Tone.warning)
      else
        _RentCard(summary: s, rent: t.rent, onPay: pay),
      if (rejected > 0)
        RowCard(
            icon: Icons.error_outline,
            tone: Tone.danger,
            title: '$rejected rejected payment(s) need attention',
            onTap: () => goTo(1)),
      if (s != null && s.arrearsTotal > 0) _Arrears(summary: s),
      const SectionTitle('Quick actions'),
      _Actions(actions: [
        if (s != null) (Icons.payments_outlined, 'Submit payment', pay),
        if (!data.readOnly)
          (
            Icons.build_outlined,
            'Report issue',
            () => open(IssueForm(repo: repo, linkId: linkId))
          ),
        (
          Icons.receipt_long_outlined,
          'Receipts',
          () => push(ReceiptsScreen(data: data, repo: repo, linkId: linkId))
        ),
        (
          Icons.description_outlined,
          'My lease',
          () => push(LeaseScreen(data: data))
        ),
        if (data.invoices.isNotEmpty)
          (Icons.request_quote_outlined, 'Invoices', () => goTo(1)),
      ]),
      SectionTitle('Recent payments',
          action: 'View all', onAction: () => goTo(1)),
      if (data.payments.isEmpty) const AppCard(child: Text('No payments yet.')),
      for (final p in data.payments.take(2))
        PaymentRow(payment: p, onTap: () => open(detail(p))),
      SectionTitle('Maintenance', action: 'View all', onAction: () => goTo(2)),
      if (latestIssue == null)
        const AppCard(child: Text('No open maintenance requests.'))
      else
        RowCard(
          icon: Icons.build,
          tone: issueTone(latestIssue.status),
          title: latestIssue.title,
          subtitle: latestIssue.assignee.isEmpty
              ? 'Not assigned yet'
              : 'Assigned to ${latestIssue.assignee}',
          badge: StatusBadge(
              issueStatus(latestIssue.status), issueTone(latestIssue.status)),
          onTap: () => goTo(2),
        ),
    ]);
  }
}

/// The one thing a tenant opens the app for: what is owed, and how to record it.
class _RentCard extends StatelessWidget {
  const _RentCard(
      {required this.summary, required this.rent, required this.onPay});
  final RentSummary summary;
  final double rent;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final paid = s.remaining <= 0;
    final pendingCoversBalance =
        !paid && s.availableToSubmit <= 0 && s.pending > 0;
    final (icon, status) = paid
        ? (Icons.check_circle, 'Paid')
        : pendingCoversBalance
            ? (Icons.hourglass_top, 'All submitted · awaiting confirmation')
            : s.pending > 0
                ? (Icons.hourglass_top, 'Awaiting confirmation')
                : (Icons.schedule, 'Not yet confirmed');
    const soft = Color(0xFFC5D9CD);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1F4D38), Color(0xFF0F2D1E)]),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${s.period} rent: ${kwacha(rent)}',
              style: const TextStyle(color: soft)),
          const SizedBox(height: 8),
          Text(kwacha(s.remaining),
              style: Theme.of(context)
                  .textTheme
                  .displaySmall
                  ?.copyWith(color: Colors.white)),
          const Text('not yet confirmed as paid this month',
              style: TextStyle(color: soft)),
          if (!paid && s.pending > 0 && s.availableToSubmit > 0)
            Text('You can submit ${kwacha(s.availableToSubmit)} more now',
                style: const TextStyle(color: soft)),
          const SizedBox(height: 12),
          Row(children: [
            Icon(icon,
                size: 18,
                color:
                    paid ? const Color(0xFF7FD3AA) : const Color(0xFFF0C060)),
            const SizedBox(width: 6),
            Expanded(
                child: Text(status,
                    style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 4),
          Text(
              'Confirmed ${kwacha(s.confirmed)} · Pending ${kwacha(s.pending)}',
              style: const TextStyle(color: soft)),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF1F4D38)),
            onPressed: onPay,
            icon: const Icon(Icons.payments),
            label: const Text('Submit a payment'),
          ),
        ]),
      ),
    );
  }
}

class _Arrears extends StatelessWidget {
  const _Arrears({required this.summary});
  final RentSummary summary;
  @override
  Widget build(BuildContext context) {
    final s = summary;
    final theme = Theme.of(context);
    final (danger, _) = toneColors(context, Tone.danger);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.warning_amber, color: danger),
          const SizedBox(width: 8),
          Expanded(
              child: Text('Outstanding rent: ${kwacha(s.arrearsTotal)}',
                  style: theme.textTheme.titleMedium?.copyWith(color: danger))),
        ]),
        if (s.lateFeesTotal > 0)
          Text('Calculated late fees: ${kwacha(s.lateFeesTotal)}'),
        if (s.rentDueDay == null)
          const Text(
              'Rent due date and late fees have not been configured by your landlord.'),
        for (final item in s.arrears)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.period,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(
                          item.dueDate.isEmpty
                              ? 'Due date not configured'
                              : 'Due date: ${item.dueDate}',
                          style: theme.textTheme.bodySmall),
                    ]),
              ),
              const SizedBox(width: 8),
              Flexible(
                  child: Text(kwacha(item.amount + item.lateFee),
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontWeight: FontWeight.w700))),
            ]),
          ),
      ]),
    );
  }
}

/// Four across, or two across when the screen is narrow or the text is large.
class _Actions extends StatelessWidget {
  const _Actions({required this.actions});
  final List<(IconData, String, VoidCallback)> actions;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final columns = box.maxWidth / 4 >= 78 * scale ? 4 : 2;
        final width = (box.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(spacing: 8, children: [
          for (final (icon, label, onTap) in actions)
            SizedBox(
              width: width,
              child: AppCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
                onTap: onTap,
                child: Column(children: [
                  Icon(icon, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 8),
                  Text(label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
        ]);
      });
}
