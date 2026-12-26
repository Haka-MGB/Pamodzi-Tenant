import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../repositories/tenant_repository.dart';
import '../widgets/common.dart';
import 'payments.dart';

List<Widget> dashboard(BuildContext context, Tenancy data, TenantRepository repo, String linkId, Future<void> Function(Widget) open, void Function(int) goTo) {
  final s = data.summary;
  if (s == null) {
    return [
      Text('${data.tenant.unit} · ${data.tenant.property}', style: Theme.of(context).textTheme.headlineSmall),
      const Text('This tenancy has ended. You can view old records only.'),
      ListTile(leading: const Icon(Icons.receipt_long), title: Text('${data.payments.length} payment record(s)'), onTap: () => goTo(1)),
      for (final document in data.documents)
        ListTile(
          leading: const Icon(Icons.description),
          title: Text(document.title),
          subtitle: Text(document.type),
          onTap: document.url.isEmpty ? null : () => launchUrl(Uri.parse(document.url), mode: LaunchMode.externalApplication),
        ),
    ];
  }
  final waiting = data.payments.where((p) => p.status == 'pending').length;
  final rejected = data.payments.where((p) => p.status == 'rejected').length;
  final active = data.issues.where((i) => i.status != 'resolved').length;
  return [
    Text(data.tenant.name, style: Theme.of(context).textTheme.headlineSmall),
    Text('${data.tenant.unit} · ${data.tenant.property}'),
    const SizedBox(height: 16),
    Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${s.period} rent: ${kwacha(data.tenant.rent)}'),
          Text(kwacha(s.remaining), style: Theme.of(context).textTheme.displaySmall),
          const Text('not yet confirmed as paid this month'),
          Text('Confirmed ${kwacha(s.confirmed)} · Pending ${kwacha(s.pending)}'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => open(PayScreen(repo: repo, linkId: linkId, period: s.period, suggested: s.remaining)),
            icon: const Icon(Icons.payments),
            label: const Text('Submit a payment'),
          ),
        ]),
      ),
    ),
    if (s.arrearsTotal > 0)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Outstanding rent: ${kwacha(s.arrearsTotal)}', style: Theme.of(context).textTheme.titleMedium),
            if (s.lateFeesTotal > 0) Text('Calculated late fees: ${kwacha(s.lateFeesTotal)}'),
            if (s.rentDueDay == null) const Text('Rent due date and late fees have not been configured by your landlord.'),
            for (final item in s.arrears)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(item.period),
                subtitle: Text(item.dueDate.isEmpty ? 'Due date not configured' : 'Due date: ${item.dueDate}'),
                trailing: Text(kwacha(item.amount + item.lateFee)),
              ),
          ]),
        ),
      ),
    ListTile(leading: const Icon(Icons.hourglass_top), title: Text('$waiting payment(s) awaiting confirmation'), onTap: () => goTo(1)),
    if (rejected > 0) ListTile(leading: const Icon(Icons.error_outline), title: Text('$rejected rejected payment(s) need attention'), onTap: () => goTo(1)),
    ListTile(leading: const Icon(Icons.build), title: Text('$active open repair request(s)'), onTap: () => goTo(2)),
    if (data.documents.isNotEmpty) ...[
      const Divider(),
      Text('Tenancy documents', style: Theme.of(context).textTheme.titleMedium),
      for (final document in data.documents)
        ListTile(
          leading: const Icon(Icons.picture_as_pdf),
          title: Text(document.title),
          subtitle: Text(document.type),
          trailing: const Icon(Icons.open_in_new),
          onTap: document.url.isEmpty ? null : () => launchUrl(Uri.parse(document.url), mode: LaunchMode.externalApplication),
        ),
    ],
  ];
}
