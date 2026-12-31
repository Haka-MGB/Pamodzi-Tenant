import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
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
  bool resendingVerification = false;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  void submit() {
    if (form.currentState!.validate())
      widget.session.signIn(email.text.trim(), password.text);
  }

  Future<void> resendVerification() async {
    final address = email.text.trim();
    if (address.isEmpty) {
      say(context, 'Enter your email first.');
      return;
    }
    setState(() => resendingVerification = true);
    try {
      await widget.session.repo.resendEmailVerification(address);
      if (mounted)
        say(context,
            'If the account needs verification, a new email has been sent.');
    } catch (e) {
      if (mounted) say(context, '$e');
    } finally {
      if (mounted) setState(() => resendingVerification = false);
    }
  }

  Future<void> forgotPassword() async {
    final controller = TextEditingController(text: email.text.trim());
    final address = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset password'),
        content: TextField(
            controller: controller,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Account email')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Send link')),
        ],
      ),
    );
    final value = address?.trim() ?? '';
    controller.dispose();
    if (value.isEmpty || !mounted) return;
    try {
      await widget.session.repo.requestPasswordReset(value);
      if (mounted)
        say(context,
            'If an account exists, a password reset link has been sent.');
    } catch (e) {
      if (mounted) say(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final clerkOnAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final clerkOnWeb = kIsWeb;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Form(
            key: form,
            child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(24),
                children: [
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(20)),
                      child: Icon(Icons.apartment,
                          size: 36,
                          color: Theme.of(context).colorScheme.onPrimary),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('PAMODZI',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium),
                  const Text('Tenant Portal', textAlign: TextAlign.center),
                  const SizedBox(height: 32),
                  Text('Welcome back',
                      style: Theme.of(context).textTheme.titleLarge),
                  const Text(
                      'Access your rent, receipts and maintenance requests.'),
                  const SizedBox(height: 20),
                  if (clerkOnAndroid || clerkOnWeb) ...[
                    if (s.message != null)
                      Notice(s.message!, tone: Tone.danger),
                    SubmitButton(
                        busy: s.busy,
                        label: 'Continue with Clerk',
                        onPressed: clerkOnWeb
                            ? () => launchUrl(Uri.parse('/sign-in'),
                                mode: LaunchMode.platformDefault)
                            : () => s.signInWithClerk()),
                    const SizedBox(height: 12),
                    Text(
                      clerkOnWeb
                          ? 'Web sign-in is managed by Clerk.'
                          : 'Android sign-in is managed by Clerk.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                  ] else ...[
                  if (s.message != null)
                    Notice(s.message!,
                        tone: s.checkEmail ? Tone.info : Tone.danger),
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.mail_outline)),
                    validator: (v) =>
                        (v ?? '').contains('@') ? null : 'Enter your email',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: password,
                    obscureText: hidden,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: hidden ? 'Show password' : 'Hide password',
                        icon: Icon(
                            hidden ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => hidden = !hidden),
                      ),
                    ),
                    validator: (v) =>
                        (v ?? '').isEmpty ? 'Enter your password' : null,
                    onFieldSubmitted: (_) => submit(),
                  ),
                  Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                          onPressed: s.busy ? null : forgotPassword,
                          child: const Text('Forgot password?'))),
                  const SizedBox(height: 8),
                  SubmitButton(
                      busy: s.busy, label: 'Sign in', onPressed: submit),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: s.busy || resendingVerification
                        ? null
                        : resendVerification,
                    child: const Text('Resend verification email'),
                  ),
                  TextButton(
                    onPressed: s.busy
                        ? null
                        : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => RegisterScreen(session: s))),
                    child: const Text('New here? Create an account'),
                  ),
                  ],
                ]),
          ),
        ),
      ),
    );
  }
}
