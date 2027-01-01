import 'package:flutter/foundation.dart';
import '../repositories/tenant_repository.dart';

class SessionViewModel extends ChangeNotifier {
  SessionViewModel(this.repo) {
    repo.api.onUnauthorized =
        () => signOut('Your session ended. Please sign in again.');
  }
  final TenantRepository repo;
  bool? signedIn;
  bool busy = false;
  String? message;
  bool checkEmail = false;

  Future<void> restore() async {
    try {
      signedIn = await repo.restore();
    } catch (_) {
      signedIn = false;
    }
    notifyListeners();
  }

  Future<void> signIn(String email, String password) =>
      _run(() => repo.login(email, password));

  Future<void> register(
          {required String name,
          required String email,
          required String phone,
          required String password}) =>
      _run(() => repo.register(
          name: name, email: email, phone: phone, password: password));

  Future<void> _run(Future<bool> Function() request) async {
    if (busy) return;
    busy = true;
    message = null;
    checkEmail = false;
    notifyListeners();
    try {
      if (await request()) {
        signedIn = true;
      } else {
        checkEmail = true;
        message =
            'Check your email and open the verification link, then sign in.';
      }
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
