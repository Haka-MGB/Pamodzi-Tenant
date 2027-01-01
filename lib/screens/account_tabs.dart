import 'package:flutter/material.dart';
import '../models/models.dart';
import '../repositories/tenant_repository.dart';
import '../widgets/common.dart';

class AlertsTab extends StatefulWidget {
  const AlertsTab({super.key, required this.repo});
  final TenantRepository repo;
  @override
  State<AlertsTab> createState() => _AlertsState();
}

class _AlertsState extends State<AlertsTab> {
  late Future<List<TenantNotification>> future = widget.repo.loadNotifications();

  Future<void> refresh() async => setState(() => future = widget.repo.loadNotifications());

  Future<void> openNotification(TenantNotification item) async {
    if (!item.isRead) {
      try {
        await widget.repo.markNotificationRead(item.id);
        await refresh();
      } catch (e) {
        if (mounted) say(context, '$e');
      }
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.message, style: Theme.of(dialogContext).textTheme.bodyLarge),
              const SizedBox(height: 16),
              Text('Received: ${item.createdAt}', style: Theme.of(dialogContext).textTheme.bodySmall),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<TenantNotification>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Column(children: [Text('${snapshot.error}'), TextButton(onPressed: refresh, child: const Text('Retry'))]);
          final items = snapshot.data ?? const [];
          if (items.isEmpty) return const EmptyState(Icons.notifications_off, 'You have no notifications yet.');
          return Column(children: [
            Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: refresh, icon: const Icon(Icons.refresh), label: const Text('Refresh'))),
            for (final item in items)
              Card(
                child: ListTile(
                  leading: Icon(item.isRead ? Icons.notifications_none : Icons.notifications_active),
                  title: Text(item.title, style: TextStyle(fontWeight: item.isRead ? FontWeight.normal : FontWeight.bold)),
                  subtitle: Text('${item.message}\n${item.createdAt}'),
                  isThreeLine: true,
                  onTap: () => openNotification(item),
                ),
              ),
          ]);
        },
      );
}

List<Widget> profile(Profile account, Tenant t, VoidCallback onConnections, VoidCallback onSignOut, VoidCallback onSettings) => [
      const ListTile(title: Text('My account')),
      InfoRow('Name', account.name),
      InfoRow('Email', account.email),
      InfoRow('Phone', account.phone),
      const Divider(),
      const ListTile(title: Text('This tenancy')),
      InfoRow('Name on record', t.name),
      InfoRow('Property', t.property),
      InfoRow('Unit', t.unit),
      InfoRow('Monthly rent', kwacha(t.rent)),
      InfoRow('Lease start', t.leaseStart),
      InfoRow('Lease end', t.leaseEnd),
      const Text('To change tenancy details, contact your landlord.'),
      const SizedBox(height: 16),
      FilledButton.tonalIcon(onPressed: onSettings, icon: const Icon(Icons.manage_accounts), label: const Text('Edit account and password')),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: onConnections, child: const Text('My landlords / add a code')),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: onSignOut, child: const Text('Sign out')),
    ];

class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({super.key, required this.repo, required this.profile});
  final TenantRepository repo;
  final Profile profile;
  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsState();
}

class _AccountSettingsState extends State<AccountSettingsScreen> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.profile.name);
  late final email = TextEditingController(text: widget.profile.email);
  late final phone = TextEditingController(text: widget.profile.phone);
  final currentPassword = TextEditingController();
  final newPassword = TextEditingController();
  bool busy = false;
  bool pendingEmailVerification = false;

  @override
  void dispose() {
    name.dispose(); email.dispose(); phone.dispose(); currentPassword.dispose(); newPassword.dispose();
    super.dispose();
  }

  Future<void> saveProfile() async {
    if (!form.currentState!.validate() || busy) return;
    setState(() => busy = true);
    try {
      final needsVerification = await widget.repo.updateProfile(name: name.text.trim(), email: email.text.trim(), phone: phone.text.trim());
      if (mounted && needsVerification) {
        setState(() => pendingEmailVerification = true);
        say(context, 'Profile saved. Verify the new email address to complete the change.');
      } else if (mounted) {
        say(context, 'Profile saved.');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        if (email.text.trim() != widget.profile.email) setState(() => pendingEmailVerification = true);
        say(context, '$e');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resendVerification() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.repo.resendEmailVerification();
      if (mounted) say(context, 'Verification link sent to the new email address.');
    } catch (e) {
      if (mounted) say(context, '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> savePassword() async {
    if (currentPassword.text.isEmpty || newPassword.text.length < 8 || busy) {
      say(context, 'Enter your current password and a new password of at least 8 characters.');
      return;
    }
    setState(() => busy = true);
    try {
      await widget.repo.changePassword(currentPassword.text, newPassword.text);
      currentPassword.clear(); newPassword.clear();
      if (mounted) say(context, 'Password changed.');
    } catch (e) {
      if (mounted) say(context, '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Account settings')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Profile', style: Theme.of(context).textTheme.titleLarge),
          Form(key: form, child: Column(children: [
            TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Full name'), validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your name' : null),
            TextFormField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email'), validator: (v) => (v ?? '').contains('@') ? null : 'Enter a valid email'),
            TextFormField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
          ])),
          const SizedBox(height: 12),
          FilledButton(onPressed: busy ? null : saveProfile, child: const Text('Save profile')),
          if (pendingEmailVerification) TextButton(onPressed: busy ? null : resendVerification, child: const Text('Resend email verification')),
          const Divider(height: 36),
          Text('Change password', style: Theme.of(context).textTheme.titleLarge),
          TextField(controller: currentPassword, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
          TextField(controller: newPassword, obscureText: true, decoration: const InputDecoration(labelText: 'New password (8 or more characters)')),
          const SizedBox(height: 12),
          FilledButton(onPressed: busy ? null : savePassword, child: const Text('Change password')),
        ]),
      );
}
