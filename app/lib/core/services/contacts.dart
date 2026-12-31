import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import 'files.dart';
import 'game.dart';
import 'native.dart';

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
    this.photo,
    this.from,
  });

  factory Contact.fromJson(String id, Json j) => Contact(
    id,
    name: j['name'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    email: j['email'] as String? ?? '',
    note: j['note'] as String? ?? '',
    favourite: j['favourite'] == true,
    photo: j['photo'] as String?,
    from: j['from'] as String?,
  );

  final String id, name, phone, email, note;
  final bool favourite;

  /// A file next to the photos, and the entry it came from in the address book.
  final String? photo, from;

  /// The number without spaces and brackets, as the phone app wants it.
  String get dial => phone.replaceAll(RegExp(r'[^0-9+*#,;]'), '');

  bool matches(String q) {
    final s = q.trim().toLowerCase(), digits = q.replaceAll(RegExp(r'[^0-9]'), '');
    return s.isEmpty ||
        [name, email, note].any((t) => t.toLowerCase().contains(s)) ||
        phone.contains(s) ||
        (digits.length > 1 && dial.contains(digits));
  }

  Contact copy({bool? favourite, String? phone, String? email, String? photo}) => Contact(
    id,
    name: name,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    note: note,
    favourite: favourite ?? this.favourite,
    photo: photo ?? this.photo,
    from: from,
  );

  /// The standard card other phones understand.
  String get vcard {
    String t(String s) => s.replaceAllMapped(RegExp(r'[\\,;]'), (m) => '\\${m[0]}').replaceAll('\n', r'\n');
    return [
      'BEGIN:VCARD',
      'VERSION:3.0',
      'FN:${t(name)}',
      'N:${t(name.split(' ').skip(1).join(' '))};${t(name.split(' ').first)};;;',
      if (phone.isNotEmpty) 'TEL;TYPE=CELL:${t(phone)}',
      if (email.isNotEmpty) 'EMAIL:${t(email)}',
      if (note.isNotEmpty) 'NOTE:${t(note)}',
      'END:VCARD',
      '',
    ].join('\r\n');
  }

  Json toJson() => {
    'name': name,
    if (phone.isNotEmpty) 'phone': phone,
    if (email.isNotEmpty) 'email': email,
    if (note.isNotEmpty) 'note': note,
    if (favourite) 'favourite': true,
    'photo': ?photo,
    'from': ?from,
  };
}

const _people = MethodChannel('halftone/people');

enum Sent { sent, cancelled, failed, none }

/// Opens the message sheet of the phone with everything filled in. The user
/// reads it and sends it, or does not.
Future<Sent> composeMessage(List<String> to, {String? body, List<File> files = const []}) async {
  final r = await native<String>(_people, 'message', {
    'to': to,
    'body': ?body,
    'files': [for (final f in files) f.path],
  });
  return Sent.values.asNameMap()[r] ?? Sent.none;
}

/// Every contact, by name.
final contactsProvider = Provider<List<Contact>>((ref) {
  final all = [for (final e in ref.watch(docsProvider('contacts')).entries) Contact.fromJson(e.key, e.value)];
  return all..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
});

extension ContactBook on WidgetRef {
  Future<void> saveContact(Contact c) => read(docsProvider('contacts').notifier).put(c.id, c.toJson());
  Future<void> removeContact(Contact c) async {
    await read(docsProvider('contacts').notifier).remove(c.id);
    await _drop(c.photo);
  }

  Future<void> _drop(String? name) async {
    if (name == null) return;
    final f = read(filesProvider).photo(name);
    if (f.existsSync()) await f.delete();
  }

  /// Gives [c] the picture in [bytes], or none.
  Future<Contact> setFace(Contact c, Uint8List? bytes) async {
    // A new name every time, or the old picture would stay in the cache.
    final name = bytes == null ? null : 'face_${Game.newId()}.jpg';
    if (bytes != null) await read(filesProvider).photo(name!).writeAsBytes(bytes, flush: true);
    final next = Contact.fromJson(c.id, {...c.toJson(), 'photo': name});
    await saveContact(next);
    await _drop(c.photo);
    return next;
  }

  /// Opens the address book of the phone. Only the people picked there come
  /// in; picking someone again brings their number up to date. Null when this
  /// device has no address book.
  Future<({int added, int updated})?> pickPeople() async {
    final list = await native<List<Object?>>(_people, 'pick');
    if (list == null) return null;
    var added = 0, updated = 0;
    for (final one in list.whereType<Map<Object?, Object?>>()) {
      final name = '${one['name'] ?? ''}'.trim(), from = '${one['id']}';
      if (name.isEmpty) continue;
      final phone = '${one['phone'] ?? ''}', email = '${one['email'] ?? ''}';
      final old = read(contactsProvider).where((c) => c.from == from).firstOrNull;
      final c = old == null
          ? Contact(Game.newId(), name: name, phone: phone, email: email, from: from)
          : old.copy(phone: phone, email: email);
      await saveContact(c);
      if (one['photo'] case final Uint8List face when c.photo == null) await setFace(c, face);
      old == null ? added++ : updated++;
    }
    return (added: added, updated: updated);
  }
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
