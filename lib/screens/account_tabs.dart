import 'package:flutter/material.dart';
import '../models/models.dart';
import '../repositories/tenant_repository.dart';
import '../viewmodels/loaders.dart';
import '../viewmodels/preferences.dart';
import '../widgets/common.dart';
import 'lease_screen.dart';

class AlertsTab extends StatelessWidget {
  const AlertsTab({super.key, required this.repo, required this.alerts});
  final TenantRepository repo;
  final Loader<List<TenantNotification>> alerts;

  Future<void> open(BuildContext context, TenantNotification item) async {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => NotificationScreen(item: item)),
    );
    if (item.isRead) return;
    try {
      await repo.markNotificationRead(item.id);
      await alerts.load();
    } catch (e) {
      if (context.mounted) say(context, '$e');
    }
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
          subtitleLines: 3,
          badge: item.isRead
              ? null
              : const StatusBadge('New', Tone.success),
          onTap: () => open(context, item),
        ),
    ]);
  }
}

/// One notification shown in full.
class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key, required this.item});
  final TenantNotification item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sent = DateTime.tryParse(item.createdAt)?.toLocal();
    final when = sent == null
        ? ''
        : '${MaterialLocalizations.of(context).formatFullDate(sent)} · '
            '${TimeOfDay.fromDateTime(sent).format(context)}';
    return Scaffold(
      appBar: AppBar(title: const Text('Notification')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: AppCard(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(item.title, style: theme.textTheme.titleLarge),
                      if (when.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(when,
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant)),
                      ],
                      const SizedBox(height: 16),
                      SelectableText(item.message,
                          style: theme.textTheme.bodyLarge),
                    ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Which field the account screen opens on.
enum SettingsField { email, phone, password }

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
  final VoidCallback onConnections, onSwitchTenancy, onSignOut;
  final ValueChanged<SettingsField> onSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preferences = PreferencesScope.of(context);
    final lease = tenancy.readOnly
        ? null
        : leaseState(tenancy.tenant.leaseEnd, DateTime.now());
    const themes = {
      'Phone setting': ThemeMode.system,
      'Light': ThemeMode.light,
      'Dark': ThemeMode.dark,
    };
    String shown(String value) => value.isEmpty ? 'Not recorded' : value;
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
      RowCard(
          icon: Icons.mail_outline,
          title: 'Email address',
          subtitle: shown(account.email),
          onTap: () => onSettings(SettingsField.email)),
      RowCard(
          icon: Icons.phone_outlined,
          tone: Tone.info,
          title: 'Phone number',
          subtitle: shown(account.phone),
          onTap: () => onSettings(SettingsField.phone)),
      RowCard(
          icon: Icons.lock_outline,
          tone: Tone.warning,
          title: 'Change password',
          onTap: () => onSettings(SettingsField.password)),
      const SectionTitle('Tenancy'),
      RowCard(
        icon: Icons.description_outlined,
        title: 'My lease and documents',
        subtitle: tenancy.readOnly ? 'Tenancy ended' : lease?.label ?? '',
        tone: lease == null
            ? Tone.success
            : lease.expired
                ? Tone.danger
                : lease.endsSoon
                    ? Tone.warning
                    : Tone.success,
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
      const SectionTitle('Appearance'),
      FilterRow(
        options: themes.keys.toList(),
        selected: themes.entries
            .firstWhere((e) => e.value == preferences.themeMode)
            .key,
        onSelected: (label) => preferences.setThemeMode(themes[label]!),
      ),
      const SectionTitle('Notifications'),
      AppCard(
        padding: EdgeInsets.zero,
        child: SwitchListTile(
          title: const Text('Unread alert count'),
          subtitle: Text(preferences.showAlertCount
              ? 'Shown on the bell'
              : 'Hidden. Alerts still arrive in the list.'),
          value: preferences.showAlertCount,
          onChanged: preferences.setShowAlertCount,
        ),
      ),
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
      {super.key, required this.repo, required this.profile, this.focus});
  final TenantRepository repo;
  final Profile profile;
  final SettingsField? focus;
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
                    autofocus: widget.focus == SettingsField.email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) =>
                        (v ?? '').contains('@') ? null : 'Enter a valid email'),
                const SizedBox(height: 12),
                TextFormField(
                    controller: phone,
                    autofocus: widget.focus == SettingsField.phone,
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
              autofocus: widget.focus == SettingsField.password,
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
