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
  List<Map<String, dynamic>> units = [];
  String? selectedUnitId;

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> findUnits() async {
    if (busy || !form.currentState!.validate()) return;
    final entered = code.text.trim();
    if (entered.length >= 32) {
      setState(() => busy = true);
      var message = 'Invitation request sent. Your landlord must approve it.';
      try {
        await widget.session.repo.acceptInvitation(entered);
        code.clear();
        await widget.account.load();
      } catch (e) {
        message = '$e';
      }
      if (!mounted) return;
      setState(() => busy = false);
      say(context, message);
      return;
    }
    setState(() { busy = true; units = []; selectedUnitId = null; });
    var message = '';
    try {
      units = await widget.session.repo.availableUnits(normalizeCode(code.text)!);
      if (units.isEmpty) message = 'There are no vacant units available under this code.';
    } catch (e) {
      message = '$e';
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (message.isNotEmpty) say(context, message);
  }

  Future<void> submit() async {
    if (busy || selectedUnitId == null) return;
    setState(() => busy = true);
    var message = 'Request sent. Your landlord must approve it.';
    try {
      await widget.session.repo.connect(normalizeCode(code.text)!, selectedUnitId!);
      code.clear();
      units = [];
      selectedUnitId = null;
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
    if (value != null && mounted) {
      setState(() { code.text = value; units = []; selectedUnitId = null; });
    }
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
              const Text('Enter a general landlord code to choose a vacant unit, or paste a specific invitation from your landlord.', textAlign: TextAlign.center),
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
                  validator: (v) { final value = (v ?? '').trim(); return normalizeCode(value) == null && value.length < 32 ? 'Enter an 8-character landlord code or paste a tenant invitation token' : null; },
                ),
              ),
              const SizedBox(height: 12),
              SubmitButton(busy: busy, label: 'Find available units', onPressed: findUnits),
              if (units.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('Choose your property and unit', style: Theme.of(context).textTheme.titleMedium),
                for (final unit in units)
                  RadioListTile<String>(
                    value: unit['id'].toString(),
                    groupValue: selectedUnitId,
                    onChanged: busy ? null : (value) => setState(() => selectedUnitId = value),
                    title: Text('${unit['unit']} · ${unit['property']}'),
                    subtitle: Text('${unit['location']}  •  Rent: ${unit['rent']}'),
                  ),
                const SizedBox(height: 8),
                SubmitButton(busy: busy, label: 'Request this unit', onPressed: submit),
              ],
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
