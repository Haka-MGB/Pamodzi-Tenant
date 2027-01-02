import 'package:flutter/material.dart';
import '../models/models.dart';
import '../repositories/tenant_repository.dart';
import '../viewmodels/loaders.dart';
import '../widgets/common.dart';
import 'lease_screen.dart';

class AlertsTab extends StatelessWidget {
  const AlertsTab({super.key, required this.repo, required this.alerts});
  final TenantRepository repo;
  final Loader<List<TenantNotification>> alerts;

  Future<void> openNotification(BuildContext context, TenantNotification item) async {
    if (!item.isRead) {
      try {
        await repo.markNotificationRead(item.id);
        await alerts.load();
      } catch (e) {
        if (context.mounted) say(context, '$e');
      }
    }
    if (!context.mounted) return;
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
  Widget build(BuildContext context) {
    final items = alerts.data;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (alerts.error != null) ...[
        Notice(alerts.error!, tone: Tone.danger),
        TextButton(onPressed: alerts.load, child: const Text('Retry')),
      ],
      if (items == null && alerts.error == null)
        const Padding(
            padding: EdgeInsets.all(32),
            child: Center(
                child: CircularProgressIndicator(semanticsLabel: 'Loading'))),
      if (items != null && items.isEmpty)
        const EmptyState(
            Icons.notifications_off, 'You have no notifications yet.'),
      for (final item in items ?? const <TenantNotification>[])
        RowCard(
          icon: item.isRead
              ? Icons.notifications_none
              : Icons.notifications_active,
          tone: item.isRead ? Tone.neutral : Tone.success,
          title: item.title,
          subtitle: '${item.message}\n${item.createdAt.split('T').first}',
          badge: item.isRead
              ? null
              : const StatusBadge('New · tap to view', Tone.success),
          onTap: () => openNotification(context, item),
        ),
    ]);
  }
}

class ProfileTab extends StatelessWidget {
  const ProfileTab(
      {super.key,
      required this.account,
      required this.tenancy,
      required this.onConnections,
      required this.onSwitchTenancy,
      required this.onSignOut,
      required this.onSettings});
  final Profile account;
  final Tenancy tenancy;
  final VoidCallback onConnections, onSwitchTenancy, onSignOut, onSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final initials = account.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: CircleAvatar(
          radius: 38,
          backgroundColor: theme.colorScheme.primary,
          child: Text(initials,
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onPrimary)),
        ),
      ),
      const SizedBox(height: 10),
      Text(account.name,
          textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
      Text('${tenancy.tenant.unit} · ${tenancy.tenant.property}',
          textAlign: TextAlign.center),
      const SectionTitle('Account'),
      DetailCard([('Email', account.email), ('Phone', account.phone)]),
      RowCard(
          icon: Icons.manage_accounts_outlined,
          title: 'Edit account and password',
          onTap: onSettings),
      const SectionTitle('Tenancy'),
      RowCard(
        icon: Icons.description_outlined,
        title: 'My lease and documents',
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) => LeaseScreen(data: tenancy))),
      ),
      RowCard(
          icon: Icons.swap_horiz,
          title: 'Change landlord',
          onTap: onSwitchTenancy),
      RowCard(
          icon: Icons.link,
          title: 'My landlords / add a code',
          onTap: onConnections),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        style:
            OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
        onPressed: onSignOut,
        icon: const Icon(Icons.logout),
        label: const Text('Sign out'),
      ),
    ]);
  }
}

class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen(
      {super.key, required this.repo, required this.profile});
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
    name.dispose();
    email.dispose();
    phone.dispose();
    currentPassword.dispose();
    newPassword.dispose();
    super.dispose();
  }

  Future<void> saveProfile() async {
    if (!form.currentState!.validate() || busy) return;
    setState(() => busy = true);
    try {
      final needsVerification = await widget.repo.updateProfile(
          name: name.text.trim(),
          email: email.text.trim(),
          phone: phone.text.trim());
      if (mounted && needsVerification) {
        setState(() => pendingEmailVerification = true);
        say(context,
            'Profile saved. Verify the new email address to complete the change.');
      } else if (mounted) {
        say(context, 'Profile saved.');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        if (email.text.trim() != widget.profile.email)
          setState(() => pendingEmailVerification = true);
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
      if (mounted)
        say(context, 'Verification link sent to the new email address.');
    } catch (e) {
      if (mounted) say(context, '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> savePassword() async {
    if (currentPassword.text.isEmpty || newPassword.text.length < 8 || busy) {
      say(context,
          'Enter your current password and a new password of at least 8 characters.');
      return;
    }
    setState(() => busy = true);
    try {
      await widget.repo.changePassword(currentPassword.text, newPassword.text);
      currentPassword.clear();
      newPassword.clear();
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
          const SectionTitle('Profile'),
          Form(
              key: form,
              child: Column(children: [
                TextFormField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Full name'),
                    validator: (v) =>
                        (v ?? '').trim().length < 2 ? 'Enter your name' : null),
                const SizedBox(height: 12),
                TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) =>
                        (v ?? '').contains('@') ? null : 'Enter a valid email'),
                const SizedBox(height: 12),
                TextFormField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone')),
              ])),
          const SizedBox(height: 12),
          FilledButton(
              onPressed: busy ? null : saveProfile,
              child: const Text('Save profile')),
          if (pendingEmailVerification)
            TextButton(
                onPressed: busy ? null : resendVerification,
                child: const Text('Resend email verification')),
          const SizedBox(height: 16),
          const SectionTitle('Change password'),
          TextField(
              controller: currentPassword,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password')),
          const SizedBox(height: 12),
          TextField(
              controller: newPassword,
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: 'New password (8 or more characters)')),
          const SizedBox(height: 12),
          FilledButton(
              onPressed: busy ? null : savePassword,
              child: const Text('Change password')),
        ]),
      );
}
