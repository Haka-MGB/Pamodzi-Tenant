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
  final name = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();
  bool hidden = true;
  bool confirmHidden = true;

  @override
  void dispose() {
    for (final controller in [
      name,
      email,
      phone,
      password,
      confirmPassword,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    await widget.session.register(
      name: name.text.trim(),
      email: email.text.trim(),
      phone: phone.text.trim(),
      password: password.text,
    );
    if (mounted &&
        (widget.session.signedIn == true || widget.session.checkEmail)) {
      Navigator.popUntil(context, (route) => route.isFirst);
    }
  }

  Widget field(
    TextEditingController controller,
    String label,
    String? Function(String) validator, {
    TextInputType? type,
    bool passwordField = false,
    bool obscure = false,
    VoidCallback? toggleVisibility,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: type,
        obscureText: obscure,
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: passwordField
              ? IconButton(
                  tooltip: obscure ? 'Show password' : 'Hide password',
                  icon: Icon(
                    obscure ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: toggleVisibility,
                )
              : null,
        ),
        validator: (value) => validator(value ?? ''),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Form(
              key: form,
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
                children: [
                  const SizedBox(height: 18),
                  Icon(
                    Icons.apartment,
                    size: 44,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'PAMODZI',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tenant Portal',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 38),
                  Text('Create account', style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 6),
                  Text(
                    'Create your account to start managing rent and maintenance.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  if (widget.session.message != null)
                    Notice(
                      widget.session.message!,
                      tone: widget.session.checkEmail ? Tone.info : Tone.danger,
                    ),
                  field(
                    name,
                    'Full name',
                    (value) =>
                        value.trim().length < 2 ? 'Enter your name' : null,
                  ),
                  field(
                    email,
                    'Email',
                    (value) => value.contains('@') ? null : 'Enter your email',
                    type: TextInputType.emailAddress,
                  ),
                  field(
                    phone,
                    'Phone (optional)',
                    (value) => value.trim().isEmpty ||
                            RegExp(r'^\+?[\d\s()-]{7,20}$')
                                .hasMatch(value.trim())
                        ? null
                        : 'Check the number',
                    type: TextInputType.phone,
                  ),
                  field(
                    password,
                    'Password',
                    (value) =>
                        value.length < 8 ? 'Use at least 8 characters' : null,
                    passwordField: true,
                    obscure: hidden,
                    toggleVisibility: () => setState(() => hidden = !hidden),
                  ),
                  field(
                    confirmPassword,
                    'Confirm password',
                    (value) => value == password.text
                        ? null
                        : 'Passwords do not match',
                    passwordField: true,
                    obscure: confirmHidden,
                    toggleVisibility: () =>
                        setState(() => confirmHidden = !confirmHidden),
                  ),
                  const SizedBox(height: 8),
                  SubmitButton(
                    busy: widget.session.busy,
                    label: 'Create account',
                    onPressed: submit,
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: widget.session.busy
                        ? null
                        : () => Navigator.pop(context),
                    child: const Text('Already have an account? Sign in'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
