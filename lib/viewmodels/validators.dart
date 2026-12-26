/// Returns the 8-character landlord code, or null if the text is not one.
String? normalizeCode(String text) {
  final t = text.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
  return RegExp(r'^[A-HJ-NP-Z2-9]{8}$').hasMatch(t) ? t : null;
}

double? parseAmount(String text) {
  final t = text.trim();
  if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(t)) return null;
  final v = double.parse(t);
  return v > 0 && v <= 1000000 ? v : null;
}

bool validTransactionId(String text, String method) =>
    method == 'Cash' && text.trim().isEmpty || RegExp(r'^[A-Za-z0-9./-]{4,40}$').hasMatch(text.replaceAll(' ', ''));
