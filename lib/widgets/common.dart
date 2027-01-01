import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

String kwacha(num n) {
  final parts = n.toStringAsFixed(2).split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
  return 'K $whole.${parts[1]}';
}

void say(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

enum Tone { success, warning, danger, info, neutral }

(Color, Color) toneColors(BuildContext context, Tone tone) {
  final t = Tones.of(context);
  final s = Theme.of(context).colorScheme;
  return switch (tone) {
    Tone.success => (t.success, t.successSoft),
    Tone.warning => (t.warning, t.warningSoft),
    Tone.danger => (t.danger, t.dangerSoft),
    Tone.info => (t.info, t.infoSoft),
    Tone.neutral => (s.onSurfaceVariant, s.outlineVariant.withValues(alpha: 0.5)),
  };
}

/// The bordered surface used for every group of content.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16), side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
          child: onTap == null ? Padding(padding: padding, child: child) : InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text.toUpperCase(),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
          ),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

class IconChip extends StatelessWidget {
  const IconChip(this.icon, {super.key, this.tone = Tone.success});
  final IconData icon;
  final Tone tone;
  @override
  Widget build(BuildContext context) {
    final (fg, bg) = toneColors(context, tone);
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, size: 22, color: fg),
    );
  }
}

/// A status in words as well as colour.
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, this.tone, {super.key});
  final String label;
  final Tone tone;
  @override
  Widget build(BuildContext context) {
    final (fg, bg) = toneColors(context, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

/// A tappable or plain row inside its own card: icon, text, optional end value.
class RowCard extends StatelessWidget {
  const RowCard({super.key, required this.icon, required this.title, this.subtitle = '', this.tone = Tone.success, this.end, this.badge, this.onTap, this.subtitleLines});
  final IconData icon;
  final String title, subtitle;
  final int? subtitleLines;
  final Tone tone;
  final String? end;
  final Widget? badge;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: LayoutBuilder(builder: (context, box) {
        // A narrow screen or large text moves the value under the title.
        final stacked = box.maxWidth < 300 * MediaQuery.textScalerOf(context).scale(1);
        final value = end == null ? null : Text(end!, style: theme.textTheme.titleMedium);
        return Row(children: [
          IconChip(icon, tone: tone),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: theme.textTheme.titleMedium),
              if (stacked && value != null) value,
              if (subtitle.isNotEmpty) Text(subtitle, maxLines: subtitleLines, overflow: subtitleLines == null ? null : TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              if (badge != null) Padding(padding: const EdgeInsets.only(top: 6), child: badge),
            ]),
          ),
          if (!stacked && value != null) ...[const SizedBox(width: 8), value],
          if (onTap != null && end == null) Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
        ]);
      }),
    );
  }
}

/// Label and value pairs in one card.
class DetailCard extends StatelessWidget {
  const DetailCard(this.rows, {super.key});
  final List<(String, String)> rows;
  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 2, child: Text(rows[i].$1, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: SelectableText(rows[i].$2.isEmpty ? 'Not recorded' : rows[i].$2,
                      textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ],
        ]),
      );
}

/// A single-choice row of filters.
class FilterRow extends StatelessWidget {
  const FilterRow({super.key, required this.options, required this.selected, required this.onSelected});
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Wrap(spacing: 8, runSpacing: 4, children: [
          for (final o in options) ChoiceChip(label: Text(o), selected: o == selected, onSelected: (_) => onSelected(o)),
        ]),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Column(children: [
            IconChip(icon, tone: Tone.neutral),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ),
      );
}

/// A full-screen load failure with a way forward.
class ErrorState extends StatelessWidget {
  const ErrorState(this.message, {super.key, required this.onRetry, this.others = const []});
  final String message;
  final VoidCallback onRetry;
  final List<(String, VoidCallback)> others;
  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const IconChip(Icons.cloud_off, tone: Tone.danger),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
            for (final (label, action) in others) TextButton(onPressed: action, child: Text(label)),
          ]),
        ),
      );
}

/// An inline form or request message.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.tone = Tone.info});
  final String text;
  final Tone tone;
  @override
  Widget build(BuildContext context) {
    final (fg, bg) = toneColors(context, tone);
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
      ),
    );
  }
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

/// Shared form submission: leaves the form only after the server accepts.
mixin Submits<T extends StatefulWidget> on State<T> {
  bool busy = false;
  Future<void> send(Future<void> Function() request, String done, {VoidCallback? onSuccess}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await request();
      if (!mounted) return;
      if (onSuccess != null) {
        onSuccess();
      } else {
        say(context, done);
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (!mounted) return;
      say(context, '$e');
      setState(() => busy = false);
    }
  }
}
