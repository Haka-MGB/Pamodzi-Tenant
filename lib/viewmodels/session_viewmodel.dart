import 'package:flutter/foundation.dart';
import '../repositories/tenant_repository.dart';

class SessionViewModel extends ChangeNotifier {
  SessionViewModel(this.repo) {
    repo.api.onUnauthorized = () => signOut('Your session ended. Please sign in again.');
  }
  final TenantRepository repo;
  bool? signedIn;
  bool busy = false;
  String? message;

  Future<void> restore() async {
    try {
      signedIn = await repo.restore();
    } catch (_) {
      signedIn = false;
    }
    notifyListeners();
  }

  Future<void> signIn(String email, String password) => _run(() => repo.login(email, password));

  Future<void> register({required String name, required String email, required String phone, required String password}) =>
      _run(() => repo.register(name: name, email: email, phone: phone, password: password));

  Future<void> _run(Future<void> Function() request) async {
    if (busy) return;
    busy = true;
    message = null;
    notifyListeners();
    try {
      await request();
      signedIn = true;
    } catch (e) {
      message = '$e';
    }
    busy = false;
    notifyListeners();
  }

  Future<void> signOut([String? reason]) async {
    signedIn = false;
    message = reason;
    notifyListeners();
    await repo.logout();
  }
}
