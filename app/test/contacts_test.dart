import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/services/contacts.dart';
import 'package:halftone/core/services/game.dart';
import 'package:halftone/design/widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'phone.dart';

void main() {
  test('entries are checked before they are saved', () {
    String? ask(String name, [String phone = '', String email = '']) =>
        contactProblem(name: name, phone: phone, email: email);
    expect(ask('Ada'), isNull);
    expect(ask('Ada', '+1 (415) 555-0100', 'ada@example.com'), isNull);
    expect(ask('  '), isNotNull);
    expect(ask('Ada', 'call me'), isNotNull);
    expect(ask('Ada', '', 'ada at example'), isNotNull);
  });

  test('search finds numbers however they are written', () {
    const c = Contact('1', name: 'Ada Lind', phone: '+1 (415) 555-0100', note: 'Plays the cello');
    expect(c.dial, '+14155550100');
    for (final q in ['ada', 'LIND', '4155', '415 555', 'cello', '']) {
      expect(c.matches(q), isTrue, reason: q);
    }
    expect(c.matches('bert'), isFalse);
  });

  testWidgets('add, find, edit, mark and delete a contact', (t) async {
    final p = await Phone.start(t);
    await p.open('/app/crew/new');
    final fields = find.byType(TextField);
    await p.tap('Save');
    expect(p.container.read(contactsProvider), isEmpty, reason: 'a name is needed');
    await t.enterText(fields.at(0), 'Ada Lind');
    await t.enterText(fields.at(1), '415 555 0100');
    await t.enterText(fields.at(2), 'ada@example.com');
    await t.enterText(fields.at(3), 'Plays the cello');
    await p.settle();
    await p.shot('contacts_new');
    await p.tap('Save');
    final saved = p.container.read(contactsProvider).single;
    expect((saved.name, saved.phone, saved.email), ('Ada Lind', '415 555 0100', 'ada@example.com'));
    expect(find.text('Call'), findsOneWidget);
    await p.tap(find.bySemanticsLabel('Add to favourites'));
    await p.shot('contacts_one');

    await p.tap(find.bySemanticsLabel('Edit Ada Lind'));
    await t.enterText(find.byType(TextField).at(0), 'Ada Lindqvist');
    await p.settle();
    await p.tap('Save');
    final edited = p.container.read(contactsProvider).single;
    expect((edited.id, edited.name, edited.favourite), (saved.id, 'Ada Lindqvist', true));
    expect(find.text('Call'), findsOneWidget, reason: 'back on the contact');

    await p.open('/app/crew');
    await p.tap('Contacts 1');
    await p.shot('contacts');
    await t.enterText(find.byType(TextField), 'nobody');
    await p.settle();
    expect(find.text('Ada Lindqvist'), findsNothing);
    await t.enterText(find.byType(TextField), '5550100');
    await p.settle();
    expect(find.text('Ada Lindqvist'), findsOneWidget);

    // It is on disk, and found from the home screen.
    late Boot boot;
    final store = p.container.read(storeProvider);
    await t.runAsync(() async => boot = await Boot.load(store));
    expect(boot.docs['contacts'], hasLength(1));
    await p.open('/');
    await p.tap(find.bySemanticsLabel('Search'));
    await t.enterText(find.byType(TextField), 'lindq');
    await p.settle();
    await p.tap('Ada Lindqvist');
    await p.tap('Delete contact');
    await p.hold(find.byType(HoldButton));
    expect(p.container.read(contactsProvider), isEmpty);
    expect(p.router.state.uri.path, '/app/crew');
  });
}
