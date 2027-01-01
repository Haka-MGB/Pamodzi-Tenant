import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Choices kept on this device only. A storage failure keeps the defaults.
class Preferences extends ChangeNotifier {
  static const _storage = FlutterSecureStorage();
  ThemeMode themeMode = ThemeMode.system;
  bool showAlertCount = true;

  Future<void> restore() async {
    try {
      final theme = await _storage.read(key: 'theme');
      final count = await _storage.read(key: 'alertCount');
      themeMode = ThemeMode.values.asNameMap()[theme] ?? ThemeMode.system;
      showAlertCount = count != 'off';
      notifyListeners();
    } catch (e) {
      debugPrint('Preferences not restored: $e');
    }
  }

  Future<void> setThemeMode(ThemeMode mode) {
    themeMode = mode;
    notifyListeners();
    return _save('theme', mode.name);
  }

  Future<void> setShowAlertCount(bool value) {
    showAlertCount = value;
    notifyListeners();
    return _save('alertCount', value ? 'on' : 'off');
  }

  Future<void> _save(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } catch (e) {
      debugPrint('Preference not saved: $e');
    }
  }
}

class PreferencesScope extends InheritedNotifier<Preferences> {
  const PreferencesScope(
      {super.key, required Preferences preferences, required super.child})
      : super(notifier: preferences);

  static Preferences of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PreferencesScope>()!.notifier!;
}
