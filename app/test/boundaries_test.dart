import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/content/lessons.dart';
import 'package:halftone/core/content/operations.dart';
import 'package:halftone/core/content/people.dart';
import 'package:halftone/core/content/research.dart';

/// The rules that keep apps apart. They read the source code itself.
void main() {
  final files = [
    for (final f in Directory('lib').listSync(recursive: true))
      if (f is File && f.path.endsWith('.dart') && !f.path.endsWith('.g.dart')) f,
  ];
  Iterable<String> imports(File f) => RegExp(
    "^(?:import|export) '([^']+)'",
    multiLine: true,
  ).allMatches(f.readAsStringSync()).map((m) => m[1]!);
  String target(File f, String i) =>
      i.startsWith('package:halftone/') ? 'lib/${i.substring(17)}' : f.parent.uri.resolve(i).toFilePath();

  test('an app imports only core, design and itself', () {
    for (final f in files) {
      final parts = f.path.split('/');
      if (parts[1] != 'apps' || parts.length < 4) continue;
      for (final i in imports(f)) {
        if (i.startsWith('dart:') || (i.startsWith('package:') && !i.startsWith('package:halftone/')))
          continue;
        final t = target(f, i);
        expect(
          t.startsWith('lib/core/') || t.startsWith('lib/design/') || t.startsWith('lib/apps/${parts[2]}/'),
          isTrue,
          reason: '${f.path} imports $t',
        );
      }
    }
  });

  test('core never imports apps or the shell', () {
    for (final f in files.where((f) => f.path.startsWith('lib/core/') || f.path.startsWith('lib/design/'))) {
      for (final i in imports(f)) {
        if (!i.startsWith('.') && !i.startsWith('package:halftone/')) continue;
        final t = target(f, i);
        expect(
          t.startsWith('lib/apps/') || t.startsWith('lib/shell/'),
          isFalse,
          reason: '${f.path} imports $t',
        );
      }
    }
  });

  test('simulated apps cannot reach a network, a socket or a scanner', () {
    // Targets and circuits live in ops, the botnet in research, the feed in scout.
    final sim = {
      for (final a in catalogue)
        if (a.reality == Reality.simulated) a.id,
      'ops',
      'scout',
      'crew',
    };
    expect(sim, {'ops', 'research', 'wheels', 'driver', 'scout', 'crew', 'tasks'});
    const never = [
      'services/net.dart',
      'secrets.dart',
      'package:http',
      'package:dio',
      'web_socket',
      'wifi',
      'bluetooth',
    ];
    for (final f in files) {
      final parts = f.path.split('/');
      if (parts[1] != 'apps' || !sim.contains(parts[2])) continue;
      for (final i in imports(f)) {
        expect(never.any(i.contains), isFalse, reason: '${f.path} imports $i');
      }
      expect(
        f.readAsStringSync(),
        isNot(matches(RegExp(r'\b(HttpClient|Socket|RawSocket|NetworkInterface|Process)\b'))),
      );
    }
  });

  test('only the gate opens connections', () {
    for (final f in files) {
      if (f.path.endsWith('core/services/net.dart')) continue;
      expect(
        f.readAsStringSync(),
        isNot(matches(RegExp(r'\b(HttpClient|RawSocket|WebSocket|Socket\.connect)\b'))),
        reason: f.path,
      );
    }
  });

  test('every link in the content leads somewhere', () {
    void check(String? route, String from) {
      if (route == null) return;
      final parts = Uri.parse(route).pathSegments;
      expect(parts.first, 'app', reason: from);
      expect(appById, contains(parts[1]), reason: '$from: $route');
      expect(movedLink(Uri.parse(route)), isNull, reason: '$from: $route');
    }

    for (final o in operations) {
      for (final s in o.steps) {
        check(s.route, o.id);
      }
      expect(o.needs.every(operationById.containsKey), isTrue);
    }
    for (final a in abilities) {
      expect(a.needs.every(abilityById.containsKey), isTrue);
      if (a.lesson != null) expect(lessonById, contains(a.lesson));
    }
    for (final p in posts) {
      expect(personById, contains(p.author));
      if (p.after != null) expect(operationById, contains(p.after));
    }
    for (final t in threads.values) {
      for (final m in t) {
        expect(m.answers.length, m.choices.length);
        if (m.after != null) expect(operationById, contains(m.after));
      }
    }
    for (final a in articles) {
      if (a.app != null) expect(appById, contains(a.app));
    }
  });

  test('nothing is left unfinished in the source', () {
    for (final f in files) {
      expect(
        f.readAsStringSync(),
        isNot(matches(RegExp(r'\b(TODO|FIXME|[Ll]orem|[Cc]oming soon)\b'))),
        reason: f.path,
      );
    }
  });

  test('a button that hides its contents from a screen reader can still be pressed', () {
    final open = RegExp(r'Semantics\((.*?)child:', dotAll: true);
    for (final f in files) {
      for (final m in open.allMatches(f.readAsStringSync())) {
        final head = m[1]!;
        if (!head.contains('button: true') || !head.contains('excludeSemantics: true')) continue;
        expect(head, contains('onTap'), reason: '${f.path}: $head');
      }
    }
  });
}
