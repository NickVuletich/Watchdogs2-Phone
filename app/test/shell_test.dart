import 'package:flutter_test/flutter_test.dart';

import 'phone.dart';

void main() {
  testWidgets('home, search and alerts', (t) async {
    final p = await Phone.start(t);
    await p.shot('home');
    expect(find.text('Wake the Kiosks'), findsOneWidget);
    await p.tap('Search');
    await p.shot('drawer');
    await t.tapAt(const Offset(200, 40));
    await p.settle();
  });
}
