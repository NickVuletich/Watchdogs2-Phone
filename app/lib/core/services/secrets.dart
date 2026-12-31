import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keys the user typed in. Kept in the system keychain, never in the database
/// or in a backup.
class Secrets {
  const Secrets();
  static const _s = FlutterSecureStorage();

  Future<String?> read(String name) async {
    try {
      return await _s.read(key: name);
    } on Object {
      return null;
    }
  }

  /// Returns false when the keychain refused.
  Future<bool> write(String name, String? value) async {
    try {
      value == null || value.isEmpty ? await _s.delete(key: name) : await _s.write(key: name, value: value);
      return true;
    } on Object {
      return false;
    }
  }
}

final secretsProvider = Provider<Secrets>((_) => const Secrets());
