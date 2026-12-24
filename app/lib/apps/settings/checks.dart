import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/net.dart';

final leakProvider = Provider<LeakCheck>(LeakCheck.new);

/// Asks Have I Been Pwned how often a password appears in known leaks.
/// Only the first five characters of its SHA-1 hash leave the phone. The
/// service answers with every hash that starts like that, and the comparison
/// happens here. The password itself is never saved or sent.
class LeakCheck {
  LeakCheck(this._ref);
  final Ref _ref;

  Future<int> count(String password) async {
    final hash = sha1.convert(utf8.encode(password)).toString().toUpperCase();
    final text = await _ref
        .read(netProvider.notifier)
        .send(
          Uri.https('api.pwnedpasswords.com', '/range/${hash.substring(0, 5)}'),
          why: 'Leaked-password check',
          // Pads every answer to a similar size, so its length says nothing.
          headers: {'Add-Padding': 'true'},
        );
    return find(text, hash.substring(5));
  }

  static int find(String answer, String tail) {
    for (final line in const LineSplitter().convert(answer)) {
      final cut = line.indexOf(':');
      if (cut > 0 && line.substring(0, cut) == tail) return int.tryParse(line.substring(cut + 1).trim()) ?? 0;
    }
    return 0;
  }
}

class Habit {
  const Habit(this.id, this.ask, this.how);
  final String id, ask, how;
}

const habits = [
  Habit(
    'manager',
    'I use a password manager',
    'It makes a different long password for every site. iPhone has one built in: Passwords.',
  ),
  Habit(
    'unique',
    'My email password is used nowhere else',
    'Whoever has your email can reset everything else.',
  ),
  Habit(
    'second',
    'My email needs a second step to sign in',
    'An authenticator app or a security key beats a code by text.',
  ),
  Habit('code', 'My phone has a six-digit code or longer', 'Four digits can be watched over your shoulder.'),
  Habit('updates', 'My phone updates itself', 'Most attacks use holes that were fixed long ago.'),
  Habit(
    'preview',
    'My lock screen hides message text',
    'Sign-in codes are readable on a locked phone otherwise.',
  ),
  Habit('find', 'I can find or erase this phone from elsewhere', 'Turn on Find My, and try it once.'),
  Habit(
    'apps',
    'I looked at app permissions this year',
    'Location and photos first. Set them to "while using" or less.',
  ),
];
