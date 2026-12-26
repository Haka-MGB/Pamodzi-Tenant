import 'package:flutter/material.dart';
import '../viewmodels/session_viewmodel.dart';
import '../widgets/common.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session});
  final SessionViewModel session;
  @override
  State<LoginScreen> createState() => _LoginState();
}

class _LoginState extends State<LoginScreen> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController(), password = TextEditingController();
  bool hidden = true;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  void submit() {
    if (form.currentState!.validate()) widget.session.signIn(email.text.trim(), password.text);
  }

  Future<void> forgotPassword() async {
    final controller = TextEditingController(text: email.text.trim());
    final address = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset password'),
        content: TextField(controller: controller, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Account email')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Send link')),
        ],
      ),
    );
    final value = address?.trim() ?? '';
    controller.dispose();
    if (value.isEmpty || !mounted) return;
    try {
      await widget.session.repo.requestPasswordReset(value);
      if (mounted) say(context, 'If an account exists, a password reset link has been sent.');
    } catch (e) {
      if (mounted) say(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Form(
            key: form,
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
              Icon(Icons.apartment, size: 64, color: Theme.of(context).colorScheme.primary),
              Text('PAMODZI', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
              const Text('Tenant Portal', textAlign: TextAlign.center),
              const SizedBox(height: 32),
              if (s.message != null)
                Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s.message!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
              TextFormField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) => (v ?? '').contains('@') ? null : 'Enter your email',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: password,
                obscureText: hidden,
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    tooltip: hidden ? 'Show password' : 'Hide password',
                    icon: Icon(hidden ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => hidden = !hidden),
                  ),
                ),
                validator: (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
                onFieldSubmitted: (_) => submit(),
              ),
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: s.busy ? null : forgotPassword, child: const Text('Forgot password?'))),
              const SizedBox(height: 8),
              SubmitButton(busy: s.busy, label: 'Sign in', onPressed: submit),
              const SizedBox(height: 12),
              TextButton(
                onPressed: s.busy ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => RegisterScreen(session: s))),
                child: const Text('New here? Create an account'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
