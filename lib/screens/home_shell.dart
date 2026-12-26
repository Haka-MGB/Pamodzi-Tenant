import 'package:flutter/material.dart';
import '../viewmodels/session_viewmodel.dart';
import '../models/models.dart';
import '../viewmodels/loaders.dart';
import '../widgets/common.dart';
import 'account_tabs.dart';
import 'connect_screen.dart';
import 'dashboard_tab.dart';
import 'maintenance.dart';
import 'payments.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.session, required this.account, required this.link});
  final SessionViewModel session;
  final AccountViewModel account;
  final Connection link;
  @override
  State<HomeShell> createState() => _HomeState();
}

class _HomeState extends State<HomeShell> {
  late final vm = Loader<Tenancy>(() => widget.session.repo.loadTenancy(widget.link.id))..load();
  late final alerts = Loader<List<TenantNotification>>(widget.session.repo.loadNotifications)..load();
  int tab = 0;

  @override
  void dispose() {
    vm.dispose();
    alerts.dispose();
    super.dispose();
  }

  Future<void> open(Widget screen) async {
    final sent = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => screen));
    if (sent == true) await refresh();
  }

  /// Reloads connections too, so an approval or move-out shows up.
  Future<void> refresh() => Future.wait([widget.account.load(), vm.load(), alerts.load()]);

  void connections() => Navigator.push(
      context, MaterialPageRoute(builder: (_) => ConnectScreen(session: widget.session, account: widget.account)));

  Widget switcher() => PopupMenuButton<String>(
        tooltip: 'Switch tenancy',
        icon: const Icon(Icons.swap_horiz),
        onSelected: (id) => id.isEmpty ? connections() : widget.account.select(id),
        itemBuilder: (_) => [
          for (final l in widget.account.viewable)
            CheckedPopupMenuItem(value: l.id, checked: l.id == widget.link.id, child: Text('${l.landlord}\n${l.title}')),
          const PopupMenuItem(value: '', child: Text('My landlords / add a code')),
        ],
      );

  void goTo(int i) => setState(() => tab = i);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([vm, alerts]),
        builder: (context, _) {
          final data = vm.data;
          if (data == null) {
            return Scaffold(
              body: vm.error == null
                  ? const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading'))
                  : ErrorState(vm.error!, onRetry: refresh, others: [('My landlords', connections), ('Sign out', widget.session.signOut)]),
            );
          }
          const titles = ['Home', 'Payments', 'Repairs', 'Alerts', 'Profile'];
          const icons = [Icons.home_outlined, Icons.receipt_long_outlined, Icons.build_outlined, Icons.notifications_none, Icons.person_outline];
          const selected = [Icons.home, Icons.receipt_long, Icons.build, Icons.notifications, Icons.person];
          final unread = alerts.data?.where((n) => !n.isRead).length ?? 0;
          Widget icon(int i, IconData d) => i == 3 && unread > 0 ? Badge.count(count: unread, child: Icon(d)) : Icon(d);
          final repo = widget.session.repo;
          final child = switch (tab) {
            0 => Dashboard(data: data, repo: repo, linkId: widget.link.id, open: open, goTo: goTo),
            1 => PaymentsTab(data: data, repo: repo, linkId: widget.link.id, open: open),
            2 => RepairsTab(data: data, repo: repo, linkId: widget.link.id, open: open),
            3 => AlertsTab(repo: repo, alerts: alerts),
            _ => ProfileTab(
                account: widget.account.data!,
                tenancy: data,
                onConnections: connections,
                onSignOut: widget.session.signOut,
                onSettings: () => open(AccountSettingsScreen(repo: repo, profile: widget.account.data!)),
              ),
          };
          return Scaffold(
            appBar: AppBar(
              title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titles[tab]),
                Text('${widget.link.landlord}${data.readOnly ? ' · read only' : ''}', style: Theme.of(context).textTheme.bodySmall),
              ]),
              actions: [
                switcher(),
                IconButton(tooltip: 'Refresh', onPressed: vm.loading ? null : refresh, icon: const Icon(Icons.refresh)),
              ],
            ),
            body: Column(children: [
              if (vm.loading) const LinearProgressIndicator(),
              if (vm.error != null) MaterialBanner(content: Text('${vm.error} Showing earlier data.'), actions: [TextButton(onPressed: vm.load, child: const Text('Retry'))]),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: refresh,
                  child: ListView(
                    key: ValueKey(tab),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: child))],
                  ),
                ),
              ),
            ]),
            bottomNavigationBar: NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: goTo,
              destinations: [
                for (var i = 0; i < titles.length; i++)
                  NavigationDestination(icon: icon(i, icons[i]), selectedIcon: icon(i, selected[i]), label: titles[i]),
              ],
            ),
          );
        },
      );
}
