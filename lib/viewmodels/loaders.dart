import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../repositories/tenant_repository.dart';

/// Loading, data and error state for one server request.
class Loader<T> extends ChangeNotifier {
  Loader(this._fetch);
  final Future<T> Function() _fetch;
  T? data;
  String? error;
  bool loading = false;
  bool _disposed = false;

  Future<void> load() async {
    loading = true;
    _notify();
    try {
      data = await _fetch();
      error = null;
    } catch (e) {
      error = '$e';
    }
    loading = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The signed-in account and which tenancy is on screen.
class AccountViewModel extends Loader<Profile> {
  AccountViewModel(TenantRepository repo) : super(repo.loadProfile);
  String? _selectedId;

  List<Connection> get viewable => data?.links.where((l) => l.viewable).toList() ?? const [];

  Connection? get selected {
    final list = viewable;
    if (list.isEmpty) return null;
    return list.firstWhere((l) => l.id == _selectedId, orElse: () => list.first);
  }

  void select(String id) {
    _selectedId = id;
    notifyListeners();
  }
}
