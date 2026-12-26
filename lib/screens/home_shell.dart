import 'package:flutter/material.dart';
import '../viewmodels/session_viewmodel.dart';
import '../models/models.dart';
import '../viewmodels/loaders.dart';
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
  int tab = 0;

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> open(Widget screen) async {
    final sent = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => screen));
    if (sent == true) await vm.load();
  }

  /// Reloads connections too, so an approval or move-out shows up.
  Future<void> refresh() => Future.wait([widget.account.load(), vm.load()]);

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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final data = vm.data;
          if (data == null) {
            return Scaffold(
              body: Center(
                child: vm.error == null
                    ? const CircularProgressIndicator(semanticsLabel: 'Loading')
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Padding(padding: const EdgeInsets.all(24), child: Text(vm.error!, textAlign: TextAlign.center)),
                        FilledButton(onPressed: refresh, child: const Text('Retry')),
                        TextButton(onPressed: connections, child: const Text('My landlords')),
                        TextButton(onPressed: widget.session.signOut, child: const Text('Sign out')),
                      ]),
              ),
            );
          }
          const titles = ['Home', 'Payments', 'Repairs', 'Alerts', 'Profile'];
          const icons = [Icons.home, Icons.receipt_long, Icons.build, Icons.notifications, Icons.person];
          final children = switch (tab) {
            0 => dashboard(context, data, widget.session.repo, widget.link.id, open, (i) => setState(() => tab = i)),
            1 => paymentList(data, widget.session.repo, widget.link.id, open),
            2 => maintenanceList(data, widget.session.repo, widget.link.id, open),
            3 => [AlertsTab(repo: widget.session.repo)],
            _ => profile(widget.account.data!, data.tenant, connections, widget.session.signOut,
                () => open(AccountSettingsScreen(repo: widget.session.repo, profile: widget.account.data!))),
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
                  child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: children),
                ),
              ),
            ]),
            bottomNavigationBar: NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) => setState(() => tab = i),
              destinations: [for (var i = 0; i < titles.length; i++) NavigationDestination(icon: Icon(icons[i]), label: titles[i])],
            ),
          );
        },
      );
}
