import 'package:flutter/material.dart';
import 'repositories/tenant_repository.dart';
import 'screens/account_gate.dart';
import 'screens/login_screen.dart';
import 'services/api_service.dart';
import 'services/token_store.dart';
import 'theme/app_theme.dart';
import 'viewmodels/session_viewmodel.dart';

void main() => runApp(PamodziApp(repo: TenantRepository(ApiService(), SecureTokenStore())));

class PamodziApp extends StatefulWidget {
  const PamodziApp({super.key, required this.repo});
  final TenantRepository repo;
  @override
  State<PamodziApp> createState() => _PamodziAppState();
}

class _PamodziAppState extends State<PamodziApp> {
  late final session = SessionViewModel(widget.repo);
  final navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    session.addListener(() {
      // Close open forms and receipts when the session ends.
      if (session.signedIn == false) navigator.currentState?.popUntil((r) => r.isFirst);
    });
    session.restore();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Pamodzi',
        debugShowCheckedModeBanner: false,
        navigatorKey: navigator,
        theme: pamodziTheme(Brightness.light),
        darkTheme: pamodziTheme(Brightness.dark),
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => switch (session.signedIn) {
            null => const Scaffold(body: Center(child: CircularProgressIndicator())),
            false => LoginScreen(session: session),
            true => AccountGate(session: session),
          },
        ),
      );
}
