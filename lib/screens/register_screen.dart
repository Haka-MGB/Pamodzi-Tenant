import 'package:flutter/material.dart';
import '../viewmodels/session_viewmodel.dart';
import '../widgets/common.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.session});
  final SessionViewModel session;
  @override
  State<RegisterScreen> createState() => _RegisterState();
}

class _RegisterState extends State<RegisterScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(), email = TextEditingController(), phone = TextEditingController(), password = TextEditingController();

  @override
  void dispose() {
    for (final c in [name, email, phone, password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    await widget.session.register(name: name.text.trim(), email: email.text.trim(), phone: phone.text.trim(), password: password.text);
    if (mounted && (widget.session.signedIn == true || widget.session.checkEmail)) Navigator.popUntil(context, (r) => r.isFirst);
  }

  Widget field(TextEditingController c, String label, String? Function(String) check, {TextInputType? type, bool hidden = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          keyboardType: type,
          obscureText: hidden,
          decoration: InputDecoration(labelText: label),
          validator: (v) => check(v ?? ''),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Create account')),
        body: ListenableBuilder(
          listenable: widget.session,
          builder: (context, _) => Form(
            key: form,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              if (widget.session.message != null)
                Notice(widget.session.message!, tone: widget.session.checkEmail ? Tone.info : Tone.danger),
              const Padding(padding: EdgeInsets.only(bottom: 16), child: Text('Create your account, then connect to your landlord with their code.')),
              field(name, 'Full name', (v) => v.trim().length < 2 ? 'Enter your name' : null),
              field(email, 'Email', (v) => v.contains('@') ? null : 'Enter your email', type: TextInputType.emailAddress),
              field(phone, 'Phone (optional)', (v) => v.trim().isEmpty || RegExp(r'^\+?[\d\s()-]{7,20}$').hasMatch(v.trim()) ? null : 'Check the number', type: TextInputType.phone),
              field(password, 'Password (8 or more characters)', (v) => v.length < 8 ? 'Use at least 8 characters' : null, hidden: true),
              SubmitButton(busy: widget.session.busy, label: 'Create account', onPressed: submit),
            ]),
          ),
        ),
      );
}
