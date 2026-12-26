import 'package:flutter/material.dart';
import '../viewmodels/loaders.dart';
import '../viewmodels/session_viewmodel.dart';
import '../widgets/common.dart';
import 'connect_screen.dart';
import 'home_shell.dart';

/// After sign-in: show a tenancy if there is one, otherwise ask for a code.
class AccountGate extends StatefulWidget {
  const AccountGate({super.key, required this.session});
  final SessionViewModel session;
  @override
  State<AccountGate> createState() => _GateState();
}

class _GateState extends State<AccountGate> {
  late final account = AccountViewModel(widget.session.repo)..load();

  @override
  void dispose() {
    account.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: account,
        builder: (context, _) {
          final link = account.selected;
          if (link != null) {
            // The key gives each tenancy its own data, so records never mix.
            return HomeShell(key: ValueKey(link.id), session: widget.session, account: account, link: link);
          }
          if (account.data != null) return ConnectScreen(session: widget.session, account: account);
          return Scaffold(
            body: account.error == null
                ? const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading'))
                : ErrorState(account.error!, onRetry: account.load, others: [('Sign out', widget.session.signOut)]),
          );
        },
      );
}
