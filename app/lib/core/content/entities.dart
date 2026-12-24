/// Fictional people and machines on the simulated city grid.
/// None of this describes or touches anything real.
enum EntityKind { device, person, system }

class Entity {
  const Entity(
    this.id,
    this.name,
    this.kind,
    this.role,
    this.place,
    this.x,
    this.y, {
    required this.facts,
    this.links = const [],
    this.actions = const ['scan'],
    this.cap = 0,
    this.regen = 0,
    this.scrip = 0,
    this.level = 1,
    this.guard = 0,
  });
  final String id, name, role;
  final EntityKind kind;

  /// Place id it sits near.
  final String place;

  /// Position on the network diagram, 0 to 1.
  final double x, y;
  final List<String> facts, links, actions;

  /// What it adds to the botnet when linked.
  final double cap, regen;

  /// What siphoning pays.
  final int scrip;
  final int level;

  /// Extra cost for every action, in cycles.
  final int guard;

  bool get linkable => actions.contains('link');
}

const entities = <Entity>[
  Entity(
    'kiosk12',
    'Parking Kiosk 12',
    EntityKind.device,
    'Payment kiosk',
    'dolores',
    .22,
    .80,
    facts: ['Still has the factory password', 'Prints 40 receipts a day', 'Bored'],
    links: ['cam_park', 'mira'],
    actions: ['scan', 'link', 'siphon'],
    cap: 6,
    regen: .5,
    scrip: 60,
  ),
  Entity(
    'cam_park',
    'Park Camera East',
    EntityKind.device,
    'Street camera',
    'dolores',
    .40,
    .88,
    facts: ['Points at a tree', 'Reports 100% uptime', 'The tree is lovely'],
    links: ['billboard'],
    actions: ['scan', 'link', 'flicker'],
    cap: 8,
    regen: .5,
  ),
  Entity(
    'mira',
    'Mira Oyelaran',
    EntityKind.person,
    'Bike messenger',
    'mission',
    .10,
    .62,
    facts: ['Halo score: 611, falling', 'Late twice this month', 'Knows every alley in the Mission'],
    links: ['lift9'],
    actions: ['scan', 'distract'],
  ),
  Entity(
    'vend4',
    'Vending Unit 4',
    EntityKind.device,
    'Snack machine',
    'ferry',
    .72,
    .82,
    facts: ['Out of everything but gum', 'Runs a full operating system', 'Why'],
    links: ['billboard', 'dock_gate'],
    actions: ['scan', 'link', 'siphon'],
    cap: 6,
    regen: .6,
    scrip: 80,
  ),
  Entity(
    'billboard',
    'Billboard 88',
    EntityKind.device,
    'Advertising screen',
    'cityhall',
    .55,
    .68,
    facts: ['Watches who watches it', 'Sells 14 seconds a minute', 'Owned by Meridian Civic'],
    links: ['signal_mkt'],
    actions: ['scan', 'link', 'flicker'],
    cap: 12,
    regen: .8,
    level: 2,
    guard: 2,
  ),
  Entity(
    'lift9',
    'Elevator 9',
    EntityKind.device,
    'Building lift',
    'pyramid',
    .20,
    .44,
    facts: ['Sends its location every second', 'It is an elevator', 'It goes up and down'],
    links: ['tomas'],
    actions: ['scan', 'link', 'reroute'],
    cap: 10,
    regen: .8,
    level: 2,
    guard: 2,
  ),
  Entity(
    'signal_mkt',
    'Market St Signals',
    EntityKind.system,
    'Traffic control',
    'ferry',
    .50,
    .48,
    facts: ['42 junctions, one login', 'Prefers cars with high Halo scores', 'Now you know why you wait'],
    links: ['relay7', 'dock_gate'],
    actions: ['scan', 'link', 'reroute'],
    cap: 16,
    regen: 1.2,
    level: 3,
    guard: 4,
  ),
  Entity(
    'tomas',
    'Tomas Quill',
    EntityKind.person,
    'Night guard, Relay 7',
    'sim_relay',
    .30,
    .26,
    facts: ['Halo score: 702', 'Reads paperbacks on shift', 'Has asked for a transfer four times'],
    links: ['relay7'],
    actions: ['scan', 'distract', 'spoof'],
    level: 3,
    guard: 2,
  ),
  Entity(
    'dock_gate',
    'Pier Zero Gate',
    EntityKind.device,
    'Gate controller',
    'sim_dock',
    .84,
    .56,
    facts: ['Opens for a van that no longer exists', 'Logs are kept for six years'],
    links: ['anselm'],
    actions: ['scan', 'link', 'spoof'],
    cap: 10,
    regen: .7,
    level: 3,
    guard: 3,
  ),
  Entity(
    'anselm',
    'Dr. Ines Anselm',
    EntityKind.person,
    'Halo architect',
    'sim_tower',
    .80,
    .32,
    facts: [
      'Wrote the first version of the score',
      'Halo score: hidden',
      'Resigned. Resignation was not accepted',
    ],
    links: ['halo'],
    actions: ['scan', 'distract', 'spoof'],
    level: 5,
    guard: 5,
  ),
  Entity(
    'relay7',
    'Relay 7 Core',
    EntityKind.system,
    'Meridian data relay',
    'sim_relay',
    .50,
    .24,
    facts: ['Copies every sensor in four districts', 'Backed up hourly', 'Never audited'],
    links: ['halo'],
    actions: ['scan', 'link', 'siphon', 'blackout'],
    cap: 24,
    regen: 2,
    scrip: 260,
    level: 5,
    guard: 8,
  ),
  Entity(
    'halo',
    'Halo',
    EntityKind.system,
    'City scoring system',
    'sim_tower',
    .56,
    .08,
    facts: ['Scores 811,204 people', 'Nobody voted for it', 'It has scored you, too'],
    actions: ['scan', 'siphon', 'blackout'],
    scrip: 500,
    level: 7,
    guard: 14,
  ),
];

final entityById = {for (final e in entities) e.id: e};

/// Base cost in cycles and heat of each action.
const actionCost = {
  'scan': (cycles: 3, heat: 1),
  'link': (cycles: 10, heat: 5),
  'siphon': (cycles: 14, heat: 12),
  'distract': (cycles: 6, heat: 4),
  'flicker': (cycles: 8, heat: 6),
  'reroute': (cycles: 12, heat: 8),
  'spoof': (cycles: 16, heat: 9),
  'blackout': (cycles: 45, heat: 35),
};

/// What each action looks like when it works.
const actionLog = {
  'scan': 'profile read',
  'link': 'joined the botnet',
  'siphon': 'rounding errors collected',
  'distract': 'phone rings. It keeps ringing',
  'flicker': 'lights stutter twice',
  'reroute': 'signals turn green',
  'spoof': 'says hello to someone who is not there',
  'blackout': 'eleven seconds of dark',
};
