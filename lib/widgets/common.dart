import 'package:flutter/material.dart';

String kwacha(num n) => 'K ${n.toStringAsFixed(2)}';

void say(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(children: [Icon(icon, size: 48), const SizedBox(height: 12), Text(text, textAlign: TextAlign.center)]),
      );
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key});
  final String label, value;
  @override
  Widget build(BuildContext context) => ListTile(title: Text(label), subtitle: SelectableText(value.isEmpty ? 'Not recorded' : value));
}

/// A form button that shows progress and cannot be pressed twice.
class SubmitButton extends StatelessWidget {
  const SubmitButton({super.key, required this.busy, required this.label, required this.onPressed});
  final bool busy;
  final String label;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: busy ? null : onPressed,
        child: Text(busy ? 'Sending…' : label),
      );
}

/// Shared form submission: closes the screen only after the server accepts.
mixin Submits<T extends StatefulWidget> on State<T> {
  bool busy = false;
  Future<void> send(Future<void> Function() request, String done) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await request();
      if (!mounted) return;
      say(context, done);
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      say(context, '$e');
      setState(() => busy = false);
    }
  }
}
