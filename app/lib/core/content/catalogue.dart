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

/// What the shell and Depot know about an app. They know nothing else.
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

const catalogue = <AppManifest>[
  AppManifest(
    'ops',
    'Ops',
    'The Press',
    'Progress',
    'Jobs from the crew, plus goals you write yourself. Track one and the whole phone points at it.',
    Hue.flare,
    Reality.mixed,
    core: true,
    preinstalled: true,
  ),
  AppManifest(
    'atlas',
    'Atlas',
    'Plate & Co.',
    'City',
    'An offline street map with landmarks, story sites, deliveries and your own pins.',
    Hue.tide,
    Reality.mixed,
    core: true,
    preinstalled: true,
    needs: ['Location'],
  ),
  AppManifest(
    'research',
    'Research',
    'The Press',
    'Progress',
    'Six branches of abilities. Spend points here and other apps change.',
    Hue.dusk,
    Reality.simulated,
    core: true,
    preinstalled: true,
  ),
  AppManifest(
    'trace',
    'Trace',
    'm0th',
    'Grid',
    'Read and nudge a fictional city network. Nothing here touches a real device.',
    Hue.tide,
    Reality.simulated,
    preinstalled: true,
  ),
  AppManifest(
    'swarm',
    'Swarm',
    'm0th',
    'Grid',
    'Your pool of borrowed cycles: capacity, regeneration, heat and linked nodes.',
    Hue.dusk,
    Reality.simulated,
    preinstalled: true,
  ),
  AppManifest(
    'crew',
    'Crew',
    'The Press',
    'People',
    'Messages from people who do not exist and mean every word.',
    Hue.rose,
    Reality.simulated,
    preinstalled: true,
  ),
  AppManifest(
    'chorus',
    'Chorus',
    'Gutter Journal',
    'People',
    'Post, follow and build reach on a fictional city feed. Posts never leave this phone.',
    Hue.flare,
    Reality.simulated,
    preinstalled: true,
  ),
  AppManifest(
    'cam',
    'Cam',
    'Good Light',
    'Media',
    'Camera with live print filters.',
    Hue.paper,
    Reality.real,
    core: true,
    preinstalled: true,
    needs: ['Camera'],
  ),
  AppManifest(
    'roll',
    'Roll',
    'Good Light',
    'Media',
    'Every photo you take here, stored on this phone only.',
    Hue.brass,
    Reality.real,
    core: true,
    preinstalled: true,
    needs: ['Photo library, only when you export'],
  ),
  AppManifest(
    'wheels',
    'Wheels',
    'Kern Motors',
    'City',
    'Choose a fictional vehicle, send it anywhere on the map and watch it arrive.',
    Hue.brass,
    Reality.simulated,
  ),
  AppManifest(
    'scout',
    'Scout',
    'Good Light',
    'City',
    'Landmarks by distance, check-ins and photo challenges.',
    Hue.leaf,
    Reality.mixed,
    needs: ['Location'],
    price: 50,
  ),
  AppManifest(
    'breaker',
    'Breaker',
    'm0th',
    'Grid',
    'Turn the tiles, close the circuit, beat the clock.',
    Hue.rose,
    Reality.simulated,
  ),
  AppManifest(
    'deck',
    'Deck',
    'Overcast Radio',
    'Media',
    'Plays original tracks and your own audio files. Playlists, queue and shuffle.',
    Hue.flare,
    Reality.real,
    price: 80,
    needs: ['Files, only when you import'],
  ),
  AppManifest(
    'earshot',
    'Earshot',
    'Overcast Radio',
    'Media',
    'Names the song playing nearby. Knows its own library offline; add a service key for everything else.',
    Hue.dusk,
    Reality.mixed,
    price: 120,
    needs: ['Microphone'],
    offline: 'Recognises Overcast tracks offline. Other songs need a connection and your own key.',
  ),
  AppManifest(
    'scope',
    'Scope',
    'Plate & Co.',
    'Tools',
    'Live instruments: compass, motion, pressure, battery, connection and position.',
    Hue.leaf,
    Reality.real,
    needs: ['Location', 'Motion'],
  ),
  AppManifest(
    'mirror',
    'Mirror',
    'Gutter Journal',
    'Tools',
    'A profile of yourself. Check for leaked passwords and see what this phone gives away.',
    Hue.paper,
    Reality.real,
    offline: 'The leaked-password check needs a connection. The rest works offline.',
  ),
  AppManifest(
    'relay',
    'Relay',
    'Home Bench',
    'Tools',
    'Controls your own lights and switches through your Home Assistant server. Comes with a demo flat.',
    Hue.brass,
    Reality.mixed,
    price: 100,
    needs: ['Local network'],
    offline: 'Works on your home network without the internet.',
  ),
  AppManifest(
    'records',
    'Records',
    'The Press',
    'Progress',
    'What you have done, counted honestly.',
    Hue.leaf,
    Reality.simulated,
  ),
  AppManifest(
    'guide',
    'Guide',
    'The Press',
    'Tools',
    'How everything works, and four short lessons that open research.',
    Hue.dusk,
    Reality.real,
    core: true,
    preinstalled: true,
  ),
  AppManifest(
    'depot',
    'Depot',
    'Plate & Co.',
    'Tools',
    'Add, pause and remove apps.',
    Hue.leaf,
    Reality.mixed,
    core: true,
    preinstalled: true,
  ),
  AppManifest(
    'settings',
    'Settings',
    'Plate & Co.',
    'Tools',
    'Look, alerts, privacy, storage and backup.',
    Hue.mute,
    Reality.real,
    core: true,
    preinstalled: true,
  ),
];

final appById = {for (final a in catalogue) a.id: a};
