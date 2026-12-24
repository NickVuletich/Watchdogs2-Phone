import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import 'game.dart';

/// Someone the user has added. Kept in the app's own database, never sent.
@immutable
class Contact {
  const Contact(
    this.id, {
    required this.name,
    this.phone = '',
    this.email = '',
    this.note = '',
    this.favourite = false,
  });

  factory Contact.fromJson(String id, Json j) => Contact(
    id,
    name: j['name'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    email: j['email'] as String? ?? '',
    note: j['note'] as String? ?? '',
    favourite: j['favourite'] == true,
  );

  final String id, name, phone, email, note;
  final bool favourite;

  /// The number without spaces and brackets, as the phone app wants it.
  String get dial => phone.replaceAll(RegExp(r'[^0-9+*#,;]'), '');

  bool matches(String q) {
    final s = q.trim().toLowerCase(), digits = q.replaceAll(RegExp(r'[^0-9]'), '');
    return s.isEmpty ||
        [name, email, note].any((t) => t.toLowerCase().contains(s)) ||
        phone.contains(s) ||
        (digits.length > 1 && dial.contains(digits));
  }

  Contact copy({bool? favourite}) =>
      Contact(id, name: name, phone: phone, email: email, note: note, favourite: favourite ?? this.favourite);

  Json toJson() => {
    'name': name,
    if (phone.isNotEmpty) 'phone': phone,
    if (email.isNotEmpty) 'email': email,
    if (note.isNotEmpty) 'note': note,
    if (favourite) 'favourite': true,
  };
}

/// Every contact, by name.
final contactsProvider = Provider<List<Contact>>((ref) {
  final all = [for (final e in ref.watch(docsProvider('contacts')).entries) Contact.fromJson(e.key, e.value)];
  return all..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
});

extension ContactBook on WidgetRef {
  Future<void> saveContact(Contact c) => read(docsProvider('contacts').notifier).put(c.id, c.toJson());
  Future<void> removeContact(Contact c) => read(docsProvider('contacts').notifier).remove(c.id);
}

/// What is wrong with an entry, or null.
String? contactProblem({required String name, required String phone, required String email}) {
  if (name.trim().isEmpty) return 'Add a name';
  if (phone.trim().isNotEmpty && !RegExp(r'^[0-9+*#(),;./\- ]{2,}$').hasMatch(phone.trim())) {
    return 'That is not a phone number';
  }
  if (email.trim().isNotEmpty && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.trim())) {
    return 'That is not an email address';
  }
  return null;
}
