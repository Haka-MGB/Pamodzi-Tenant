import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/models.dart';
import '../repositories/tenant_repository.dart';
import '../widgets/common.dart';

Tone issueTone(String status) => status == 'resolved'
    ? Tone.success
    : status == 'open'
        ? Tone.info
        : Tone.warning;
String issueStatus(String status) => status == 'resolved'
    ? 'Resolved'
    : status == 'open'
        ? 'Open'
        : 'In progress';
String capital(String v) =>
    v.isEmpty ? v : '${v[0].toUpperCase()}${v.substring(1)}';

class RepairsTab extends StatefulWidget {
  const RepairsTab(
      {super.key,
      required this.data,
      required this.repo,
      required this.linkId,
      required this.open});
  final Tenancy data;
  final TenantRepository repo;
  final String linkId;
  final Future<void> Function(Widget) open;
  @override
  State<RepairsTab> createState() => _RepairsState();
}

class _RepairsState extends State<RepairsTab> {
  String filter = 'All';

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final shown = data.issues
        .where((i) => filter == 'All' || issueStatus(i.status) == filter)
        .toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!data.readOnly) ...[
        FilledButton.icon(
          onPressed: () =>
              widget.open(IssueForm(repo: widget.repo, linkId: widget.linkId)),
          icon: const Icon(Icons.add),
          label: const Text('Report a problem'),
        ),
        const SizedBox(height: 12),
      ],
      if (data.issues.isEmpty)
        const EmptyState(Icons.build, 'No maintenance requests.')
      else ...[
        FilterRow(
            options: const ['All', 'Open', 'In progress', 'Resolved'],
            selected: filter,
            onSelected: (v) => setState(() => filter = v)),
        if (shown.isEmpty)
          EmptyState(
              Icons.filter_list_off, 'Nothing marked ${filter.toLowerCase()}.'),
        for (final issue in shown)
          IssueCard(
              key: ValueKey<Object>(issue.id.isEmpty ? issue : issue.id),
              issue: issue,
              repo: widget.repo,
              linkId: widget.linkId,
              readOnly: data.readOnly),
      ],
    ]);
  }
}

class IssueCard extends StatefulWidget {
  const IssueCard(
      {super.key,
      required this.issue,
      required this.repo,
      required this.linkId,
      required this.readOnly});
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
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file == null || !mounted) return;
    setState(() => busy = true);
    try {
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => localPhoto = bytes);
      await widget.repo.uploadIssuePhoto(widget.linkId, widget.issue.id, bytes);
      if (mounted) say(context, 'Maintenance photo uploaded.');
    } catch (e) {
      if (mounted) {
        setState(() => localPhoto = null);
        say(context, '$e');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final issue = widget.issue;
    final tone = issueTone(issue.status);
    return AppCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: IconChip(Icons.build, tone: tone),
        title:
            Text(issue.title, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(issueStatus(issue.status), tone),
                Text(
                    [
                      if (issue.priority.isNotEmpty)
                        '${capital(issue.priority)} priority',
                      if (issue.date.isNotEmpty) issue.date
                    ].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall),
              ]),
        ),
        childrenPadding: const EdgeInsets.all(16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              '${issue.category}: ${issue.description.isEmpty ? 'No description' : issue.description}'),
          const SizedBox(height: 8),
          Text(issue.assignee.isEmpty
              ? 'Not assigned yet'
              : 'Assigned to ${issue.assignee}'),
          if (localPhoto != null)
            Padding(
                padding: const EdgeInsets.only(top: 12),
                child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(localPhoto!,
                        height: 180, fit: BoxFit.cover)))
          else if (issue.photoUrl.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(issue.photoUrl,
                    height: 180,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Text('The photo could not be loaded.')),
              ),
            ),
          if (!widget.readOnly && issue.photoUrl.isEmpty && localPhoto == null)
            TextButton.icon(
                onPressed: busy ? null : addPhoto,
                icon: const Icon(Icons.add_a_photo),
                label: Text(busy ? 'Uploading…' : 'Add repair photo')),
        ],
      ),
    );
  }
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

  Widget pick(String label, String value, List<String> options,
          void Function(String) onPick) =>
      DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final o in options)
            DropdownMenuItem(value: o, child: Text(capital(o)))
        ],
        onChanged: (v) => onPick(v!),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Report a problem')),
        body: Form(
          key: form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            pick(
                'Category',
                category,
                ['Plumbing', 'Electrical', 'Roof', 'Security', 'General'],
                (v) => category = v),
            const SizedBox(height: 12),
            TextFormField(
              controller: title,
              maxLength: 160,
              decoration: const InputDecoration(labelText: 'Title'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Add a title' : null,
            ),
            const SizedBox(height: 4),
            TextFormField(
                controller: description,
                maxLength: 1000,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Description')),
            pick('Priority', priority, ['urgent', 'high', 'medium', 'low'],
                (v) => priority = v),
            const SizedBox(height: 16),
            SubmitButton(
              busy: busy,
              label: 'Send report',
              onPressed: () {
                if (!form.currentState!.validate()) return;
                send(() async {
                  await widget.repo.reportIssue(widget.linkId,
                      title: title.text.trim(),
                      description: description.text.trim(),
                      category: category,
                      priority: priority);
                }, 'Report sent. You can attach a photo from the repair request.');
              },
            ),
          ]),
        ),
      );
}
