import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/models.dart';
import '../repositories/tenant_repository.dart';
import '../widgets/common.dart';

List<Widget> maintenanceList(Tenancy data, TenantRepository repo, String linkId, Future<void> Function(Widget) open) => [
      if (!data.readOnly) FilledButton.icon(onPressed: () => open(IssueForm(repo: repo, linkId: linkId)), icon: const Icon(Icons.add), label: const Text('Report a problem')),
      if (data.issues.isEmpty) const EmptyState(Icons.build, 'No repair requests.'),
      for (final issue in data.issues)
        IssueCard(issue: issue, repo: repo, linkId: linkId, readOnly: data.readOnly),
    ];

class IssueCard extends StatefulWidget {
  const IssueCard({super.key, required this.issue, required this.repo, required this.linkId, required this.readOnly});
  final Issue issue;
  final TenantRepository repo;
  final String linkId;
  final bool readOnly;
  @override
  State<IssueCard> createState() => _IssueCardState();
}

class _IssueCardState extends State<IssueCard> {
  Uint8List? localPhoto;
  bool busy = false;

  Future<void> addPhoto() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file == null || !mounted) return;
    setState(() => busy = true);
    try {
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => localPhoto = bytes);
      await widget.repo.uploadIssuePhoto(widget.linkId, widget.issue.id, bytes);
      if (mounted) say(context, 'Repair photo uploaded.');
    } catch (e) {
      if (mounted) { setState(() => localPhoto = null); say(context, '$e'); }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
        child: ExpansionTile(
          title: Text(widget.issue.title),
          subtitle: Text('${widget.issue.status} · ${widget.issue.priority} · ${widget.issue.date}'),
          childrenPadding: const EdgeInsets.all(16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.issue.category}: ${widget.issue.description.isEmpty ? 'No description' : widget.issue.description}'),
            Text(widget.issue.assignee.isEmpty ? 'Not assigned yet' : 'Assigned to ${widget.issue.assignee}'),
            if (localPhoto != null) Padding(padding: const EdgeInsets.only(top: 12), child: Image.memory(localPhoto!, height: 180, fit: BoxFit.cover))
            else if (widget.issue.photoUrl.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Image.network(widget.issue.photoUrl, height: 180, fit: BoxFit.cover)),
            if (!widget.readOnly && widget.issue.photoUrl.isEmpty && localPhoto == null)
              TextButton.icon(onPressed: busy ? null : addPhoto, icon: const Icon(Icons.add_a_photo), label: Text(busy ? 'Uploading…' : 'Add repair photo')),
          ],
        ),
      );
}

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
                send(() async {
                  await widget.repo.reportIssue(widget.linkId, title: title.text.trim(), description: description.text.trim(), category: category, priority: priority);
                }, 'Report sent. You can attach a photo from the repair request.');
              },
            ),
          ]),
        ),
      );
}
