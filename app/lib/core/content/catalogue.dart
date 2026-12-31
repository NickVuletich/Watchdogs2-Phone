import 'package:flutter/painting.dart';

import '../../design/tokens.dart';

/// How honest an app is about the real world.
enum Reality {
  /// Works with real data and hardware.
  real('Real'),

  /// Fiction. Always carries a SIM tag.
  simulated('Simulated'),

  /// Real features next to clearly marked simulated ones.
  mixed('Real + sim');

  const Reality(this.label);
  final String label;
}

/// What the shell and App Shop know about an app. They know nothing else.
///
/// The [id] is stored in saved progress, layouts and links, so it never
/// changes. Only the [name] is shown.
class AppManifest {
  const AppManifest(
    this.id,
    this.name,
    this.maker,
    this.category,
    this.about,
    this.color,
    this.reality, {
    this.core = false,
    this.preinstalled = false,
    this.price = 0,
    this.level = 1,
    this.needs = const [],
    this.offline = 'Works fully offline.',
  });
  final String id, name, maker, category, about, offline;
  final Color color;
  final Reality reality;

  /// Part of the phone. Cannot be removed.
  final bool core;
  final bool preinstalled;
  final int price, level;

  /// Device permissions it may ask for, in plain words.
  final List<String> needs;
}

/// Six apps built in version 0.3 and set aside on 25 December 2026, because the
/// owner has not approved them. They are not on the phone in any way: no icon,
/// page, link, alert, award or help. Their code and their part of a saved game
/// stay. `--dart-define=ASIDE=true` brings them back for a look or a test.
const asideOn = bool.fromEnvironment('ASIDE');
const asideApps = {'clock', 'tasks', 'film', 'rivals', 'ghosts', 'dash'};

/// The apps of the phone.
final catalogue = [
  for (final a in _all)
    if (asideOn || !asideApps.contains(a.id)) a,
];

const _all = <AppManifest>[
  AppManifest(
    'clock',
    'Clock',
    'Kern Motors',
    'Tools',
    'Alarms with tones of its own, several timers, a stopwatch and the time in other cities.',
    Hue.flare,
    Reality.real,
    core: true,
    preinstalled: true,
    needs: ['Alarms or notifications, when you set one'],
  ),
  AppManifest(
    'atlas',
    'Maps',
    'Plate & Co.',
    'City',
    'An offline street map with routes, landmarks, story sites, targets, deliveries and your own pins.',
    Hue.dusk,
    Reality.mixed,
    core: true,
    preinstalled: true,
    needs: ['Location'],
  ),
  AppManifest(
    'ops',
    'Operations',
    'The Press',
    'Progress',
    'Jobs from the crew, simulated targets, circuits, awards and goals you write yourself.',
    Hue.paper,
    Reality.mixed,
    core: true,
    preinstalled: true,
  ),
  AppManifest(
    'tasks',
    'Challenges',
    'The Press',
    'Progress',
    'Three small challenges a day and three bigger ones a week, from all over the phone.',
    Hue.leaf,
    Reality.simulated,
    preinstalled: true,
    needs: ['Notifications, only for the reminder'],
  ),
  AppManifest(
    'research',
    'Research',
    'The Press',
    'Progress',
    'Six branches of abilities, and the simulated botnet that powers them.',
    Hue.paper,
    Reality.simulated,
    core: true,
    preinstalled: true,
  ),
  AppManifest(
    'wheels',
    'Car Delivery',
    'Kern Motors',
    'City',
    'Choose a fictional vehicle, send it anywhere on the map and watch it arrive.',
    Hue.leaf,
    Reality.simulated,
  ),
  AppManifest(
    'driver',
    'Driver',
    'Overlap Rides',
    'City',
    'Take fictional passengers across the city. Drive the way they like it and they pay for it.',
    Hue.amber,
    Reality.simulated,
    preinstalled: true,
  ),
  AppManifest(
    'depot',
    'App Shop',
    'Plate & Co.',
    'Tools',
    'Add, pause and remove apps.',
    Hue.amber,
    Reality.mixed,
    core: true,
    preinstalled: true,
  ),
  AppManifest(
    'deck',
    'Music',
    'Overcast Radio',
    'Media',
    'Plays original tracks, your own files and the songs on this phone, and names what is playing nearby.',
    Hue.flare,
    Reality.real,
    price: 80,
    needs: [
      'Files, only when you import',
      'Music library, only when you open it',
      'Microphone, only when you use Song Finder',
    ],
    offline: 'Works offline. Song Finder needs a connection and your own key for songs it does not know.',
  ),
  AppManifest(
    'scout',
    'Photo Scout',
    'Good Light',
    'City',
    'Landmarks by distance, check-ins, photo challenges and a fictional city feed for your pictures.',
    Hue.brass,
    Reality.mixed,
    preinstalled: true,
    needs: ['Location'],
  ),
  AppManifest(
    'cam',
    'Camera',
    'Good Light',
    'Media',
    'Takes photos, with live filters.',
    Hue.tide,
    Reality.real,
    core: true,
    preinstalled: true,
    needs: ['Camera'],
  ),
  AppManifest(
    'roll',
    'Gallery',
    'Good Light',
    'Media',
    'Every photo you take here, with albums and an editor, stored on this phone only.',
    Hue.tide,
    Reality.real,
    core: true,
    preinstalled: true,
    needs: ['Photo library, only for the photos you pick or save'],
  ),
  AppManifest(
    'film',
    'Director',
    'Good Light',
    'Media',
    'Cuts your photos into a film with movement, titles and music, and saves it as a video.',
    Hue.flare,
    Reality.real,
    preinstalled: true,
    needs: ['Photo library, only when you save a film'],
  ),
  AppManifest(
    'rivals',
    'Rivals',
    'Overcast Radio',
    'Play',
    'Circuit duels on one phone, with a phone nearby or against the crew, and the boards of the city.',
    Hue.dusk,
    Reality.mixed,
    needs: ['Local network, only to find a phone nearby'],
    offline: 'Works offline. Two phones talk to each other directly.',
  ),
  AppManifest(
    'ghosts',
    'Phantoms',
    'Overcast Radio',
    'Play',
    'Creatures that only your camera shows. Turn around, find them, catch them before they reach you.',
    Hue.tide,
    Reality.mixed,
    price: 60,
    needs: ['Camera', 'Motion'],
  ),
  AppManifest(
    'dash',
    'Street Run',
    'Kern Motors',
    'Play',
    'Collect as much as you can along the real streets of the city, from the sofa or on your own feet.',
    Hue.amber,
    Reality.mixed,
    needs: ['Location and motion, only for runs on foot'],
  ),
  AppManifest(
    'crew',
    'Contacts',
    'The Press',
    'People',
    'Your own contacts, kept on this phone, next to messages from the fictional crew.',
    Hue.amber,
    Reality.mixed,
    core: true,
    preinstalled: true,
  ),
  AppManifest(
    'guide',
    'Guide',
    'The Press',
    'Tools',
    'How everything works, and four short lessons that open research.',
    Hue.brass,
    Reality.real,
    core: true,
    preinstalled: true,
  ),
  AppManifest(
    'settings',
    'Settings',
    'Plate & Co.',
    'Tools',
    'Look, alerts, privacy, sensors, home control, storage and backup.',
    Hue.dusk,
    Reality.real,
    core: true,
    preinstalled: true,
    needs: ['Motion, for the sensors', 'Local network, for home control'],
  ),
];

final appById = {for (final a in catalogue) a.id: a};

/// Apps of earlier versions that are now a page of another app. Saved
/// progress and old alerts still name them.
const movedApps = <String, ({String app, String page})>{
  'trace': (app: 'ops', page: 'targets'),
  'breaker': (app: 'ops', page: 'circuits'),
  'records': (app: 'ops', page: 'awards'),
  'swarm': (app: 'research', page: 'botnet'),
  'chorus': (app: 'scout', page: 'feed'),
  'earshot': (app: 'deck', page: 'find'),
  'scope': (app: 'settings', page: 'sensors'),
  'mirror': (app: 'settings', page: 'check'),
  'relay': (app: 'settings', page: 'home'),
};

/// The present address of [link], or null when it has not moved.
String? movedLink(Uri link) {
  final parts = link.pathSegments;
  if (parts.length < 2 || parts.first != 'app') return null;
  final to = movedApps[parts[1]];
  if (to == null) return null;
  return Uri(
    path: ['/app', to.app, to.page, ...parts.skip(2)].join('/'),
    query: link.hasQuery ? link.query : null,
  ).toString();
}
