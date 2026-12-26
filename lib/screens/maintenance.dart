import 'package:flutter/material.dart';
import '../models/models.dart';
import '../repositories/tenant_repository.dart';
import '../widgets/common.dart';

List<Widget> maintenanceList(Tenancy data, TenantRepository repo, String linkId, Future<void> Function(Widget) open) => [
      if (!data.readOnly) FilledButton.icon(onPressed: () => open(IssueForm(repo: repo, linkId: linkId)), icon: const Icon(Icons.add), label: const Text('Report a problem')),
      if (data.issues.isEmpty) const EmptyState(Icons.build, 'No repair requests.'),
      for (final i in data.issues)
        Card(
          child: ExpansionTile(
            title: Text(i.title),
            subtitle: Text('${i.status} · ${i.priority} · ${i.date}'),
            childrenPadding: const EdgeInsets.all(16),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${i.category}: ${i.description.isEmpty ? 'No description' : i.description}'),
              Text(i.assignee.isEmpty ? 'Not assigned yet' : 'Assigned to ${i.assignee}'),
            ],
          ),
        ),
    ];

class IssueForm extends StatefulWidget {
  const IssueForm({super.key, required this.repo, required this.linkId});
  final TenantRepository repo;
  final String linkId;
  @override
  State<IssueForm> createState() => _IssueState();
}

class _IssueState extends State<IssueForm> with Submits {
  final form = GlobalKey<FormState>();
  final title = TextEditingController(), description = TextEditingController();
  String category = 'Plumbing', priority = 'medium';

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  Widget pick(String label, String value, List<String> options, void Function(String) onPick) => DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(labelText: label),
        items: [for (final o in options) DropdownMenuItem(value: o, child: Text(o))],
        onChanged: (v) => onPick(v!),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Report a problem')),
        body: Form(
          key: form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            pick('Category', category, ['Plumbing', 'Electrical', 'Roof', 'Security', 'General'], (v) => category = v),
            const SizedBox(height: 12),
            TextFormField(
              controller: title,
              maxLength: 160,
              decoration: const InputDecoration(labelText: 'Title'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Add a title' : null,
            ),
            TextFormField(controller: description, maxLength: 1000, maxLines: 4, decoration: const InputDecoration(labelText: 'Description')),
            pick('Priority', priority, ['urgent', 'high', 'medium', 'low'], (v) => priority = v),
            const SizedBox(height: 16),
            SubmitButton(
              busy: busy,
              label: 'Send report',
              onPressed: () {
                if (!form.currentState!.validate()) return;
                send(() => widget.repo.reportIssue(widget.linkId, title: title.text.trim(), description: description.text.trim(), category: category, priority: priority),
                    'Report sent to your landlord.');
              },
            ),
          ]),
        ),
      );
}
