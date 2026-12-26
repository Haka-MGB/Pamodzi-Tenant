import 'package:flutter/material.dart';
import '../viewmodels/loaders.dart';
import '../viewmodels/session_viewmodel.dart';
import '../viewmodels/validators.dart';
import '../widgets/common.dart';
import 'scan_screen.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key, required this.session, required this.account});
  final SessionViewModel session;
  final AccountViewModel account;
  @override
  State<ConnectScreen> createState() => _ConnectState();
}

class _ConnectState extends State<ConnectScreen> {
  final form = GlobalKey<FormState>();
  final code = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() => busy = true);
    var message = 'Request sent. Your landlord must approve it.';
    try {
      await widget.session.repo.connect(normalizeCode(code.text)!);
      code.clear();
      await widget.account.load();
    } catch (e) {
      message = '$e';
    }
    if (!mounted) return;
    setState(() => busy = false);
    say(context, message);
  }

  Future<void> scan() async {
    final value = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const ScanScreen()));
    if (value != null && mounted) code.text = value;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My landlords'), actions: [
          IconButton(tooltip: 'Refresh', onPressed: widget.account.load, icon: const Icon(Icons.refresh)),
          IconButton(tooltip: 'Sign out', onPressed: widget.session.signOut, icon: const Icon(Icons.logout)),
        ]),
        body: ListenableBuilder(
          listenable: widget.account,
          builder: (context, _) => RefreshIndicator(
            onRefresh: widget.account.load,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
              const Center(child: IconChip(Icons.link)),
              const SizedBox(height: 12),
              Text('Connect to your landlord', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              const Text('Enter or scan the code your landlord sent you.', textAlign: TextAlign.center),
              const SizedBox(height: 20),
              Form(
                key: form,
                child: TextFormField(
                  controller: code,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: 'Landlord code',
                    suffixIcon: IconButton(tooltip: 'Scan QR code', onPressed: scan, icon: const Icon(Icons.qr_code_scanner)),
                  ),
                  validator: (v) => normalizeCode(v ?? '') == null ? 'The code has 8 letters and numbers' : null,
                ),
              ),
              const SizedBox(height: 12),
              SubmitButton(busy: busy, label: 'Ask to connect', onPressed: submit),
              const SizedBox(height: 24),
              if (widget.account.error != null) Notice(widget.account.error!, tone: Tone.danger),
              if (widget.account.data?.links.isNotEmpty ?? false) const SectionTitle('Your requests'),
              for (final l in widget.account.data?.links ?? const [])
                RowCard(
                  icon: l.status == 'approved' ? Icons.check_circle : l.status == 'pending' ? Icons.hourglass_top : Icons.home_work_outlined,
                  tone: l.status == 'approved' ? Tone.success : l.status == 'pending' ? Tone.warning : l.status == 'rejected' ? Tone.danger : Tone.neutral,
                  title: l.landlord,
                  subtitle: l.unit.isEmpty ? '' : l.title,
                  badge: StatusBadge(l.statusLabel, l.status == 'approved' ? Tone.success : l.status == 'pending' ? Tone.warning : l.status == 'rejected' ? Tone.danger : Tone.neutral),
                ),
            ]),
          ),
        ),
      );
}
