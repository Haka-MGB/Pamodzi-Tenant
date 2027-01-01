import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../widgets/common.dart';

class LeaseScreen extends StatelessWidget {
  const LeaseScreen({super.key, required this.data});
  final Tenancy data;

  @override
  Widget build(BuildContext context) {
    final t = data.tenant;
    return Scaffold(
      appBar: AppBar(title: const Text('My lease')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (data.readOnly) const Notice('This tenancy has ended. These are your past records.', tone: Tone.warning),
        DetailCard([
          ('Name on record', t.name),
          ('Property', t.property),
          ('Unit', t.unit),
          ('Monthly rent', kwacha(t.rent)),
          ('Lease start', t.leaseStart),
          ('Lease end', t.leaseEnd),
          if (!data.readOnly)
            ('Status', leaseState(t.leaseEnd, DateTime.now())?.label ?? ''),
        ]),
        const Text('To change tenancy details, contact your landlord.'),
        const SectionTitle('Documents'),
        if (data.documents.isEmpty) const EmptyState(Icons.folder_open, 'No documents have been shared yet.'),
        for (final document in data.documents)
          RowCard(
            icon: Icons.picture_as_pdf,
            title: document.title,
            subtitle: document.type,
            onTap: document.url.isEmpty ? null : () => launchUrl(Uri.parse(document.url), mode: LaunchMode.externalApplication),
          ),
      ]),
    );
  }
}
