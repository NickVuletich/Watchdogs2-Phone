import 'package:flutter/painting.dart';

import '../../design/tokens.dart';
import '../model/modifiers.dart';

enum Branch {
  botnet('Botnet', 'More nodes, more cycles, less waiting', Hue.dusk),
  hacking('Hacking', 'See more and do more to the city grid', Hue.tide),
  vehicles('Vehicles', 'Faster deliveries and better prices', Hue.brass),
  scouting('Scouting', 'Photos and places pay better', Hue.leaf),
  followers('Followers', 'Reach people and get paid for it', Hue.flare),
  circuits('Circuits', 'Time and tools for closing circuits', Hue.amber);

  const Branch(this.label, this.about, this.color);
  final String label, about;
  final Color color;
}

class Ability {
  const Ability(
    this.id,
    this.branch,
    this.name,
    this.about, {
    required this.cost,
    required this.x,
    required this.y,
    this.needs = const [],
    this.keys = 0,
    this.mods = const {},
    this.action,
    this.lesson,
  });

  final String id, name, about;
  final Branch branch;
  final int cost, keys;

  /// Position in the branch: [x] from -1 to 1, [y] is the row.
  final double x;
  final int y;
  final List<String> needs;
  final Map<Mod, double> mods;

  /// Target action this unlocks.
  final String? action;

  /// Guide lesson that must be finished first.
  final String? lesson;

  /// Plain statement of what changes.
  String get effect {
    String pct(double v) => '${(v * 100).round()}%';
    return [
      if (action != null) 'Unlocks "${actionNames[action]}" on targets',
      for (final MapEntry(:key, :value) in mods.entries)
        switch (key) {
          Mod.swarmCap => '+${value.round()} maximum cycles',
          Mod.swarmRegen => '+${value.toStringAsFixed(1)} cycles a minute',
          Mod.traceDiscount => 'Target actions cost ${pct(value)} less',
          Mod.heatShield => 'Actions leave ${pct(value)} less heat',
          Mod.deliverySpeed => 'Deliveries arrive ${pct(value)} sooner',
          Mod.dealerDiscount => 'Vehicles and fees cost ${pct(value)} less',
          Mod.fieldBonus => '${pct(value)} more signal from photos and places',
          Mod.reachBonus => '${pct(value)} more reach from posts',
          Mod.scripBonus => '${pct(value)} more scrip',
          Mod.breakerTime => '+${value.round()} seconds per circuit',
          Mod.breakerHints => '+${value.round()} hint per circuit',
          Mod.scoutRange => 'Check in from ${value.round()} m further away',
        },
    ].join('. ');
  }
}

const actionNames = {
  'scan': 'Scan',
  'link': 'Link node',
  'siphon': 'Siphon',
  'distract': 'Distract',
  'flicker': 'Flicker',
  'reroute': 'Reroute',
  'spoof': 'Spoof ID',
  'blackout': 'Blackout',
};

const abilities = <Ability>[
  // Botnet
  Ability(
    'sw_root',
    Branch.botnet,
    'First Threads',
    'Teach idle machines to share a little time.',
    cost: 1,
    x: 0,
    y: 0,
    mods: {Mod.swarmCap: 10},
  ),
  Ability(
    'sw_pool',
    Branch.botnet,
    'Deeper Pool',
    'Nodes keep a reserve instead of idling.',
    cost: 2,
    x: -.6,
    y: 1,
    needs: ['sw_root'],
    mods: {Mod.swarmCap: 20},
  ),
  Ability(
    'sw_pulse',
    Branch.botnet,
    'Fast Pulse',
    'Shorter check-in interval between nodes.',
    cost: 2,
    x: .6,
    y: 1,
    needs: ['sw_root'],
    mods: {Mod.swarmRegen: 2},
  ),
  Ability(
    'sw_quiet',
    Branch.botnet,
    'Quiet Hours',
    'Work is spread out so nobody notices a spike.',
    cost: 3,
    x: 0,
    y: 2,
    needs: ['sw_pool', 'sw_pulse'],
    mods: {Mod.heatShield: .3},
    lesson: 'heat',
  ),
  Ability(
    'sw_choir',
    Branch.botnet,
    'The Choir',
    'Every node hears every other node.',
    cost: 5,
    keys: 1,
    x: 0,
    y: 3,
    needs: ['sw_quiet'],
    mods: {Mod.swarmCap: 50, Mod.swarmRegen: 4},
  ),
  // Hacking
  Ability(
    'tr_eyes',
    Branch.hacking,
    'Second Look',
    'Read a target twice for the price of once.',
    cost: 1,
    x: 0,
    y: 0,
    mods: {Mod.traceDiscount: .1},
  ),
  Ability(
    'tr_siphon',
    Branch.hacking,
    'Loose Change',
    'Round-off errors have to go somewhere.',
    cost: 2,
    x: -.6,
    y: 1,
    needs: ['tr_eyes'],
    action: 'siphon',
  ),
  Ability(
    'tr_flicker',
    Branch.hacking,
    'Bad Bulb',
    'Lights are the easiest thing to argue with.',
    cost: 2,
    x: .6,
    y: 1,
    needs: ['tr_eyes'],
    action: 'flicker',
  ),
  Ability(
    'tr_spoof',
    Branch.hacking,
    'Borrowed Name',
    'Be whoever the door is expecting.',
    cost: 3,
    x: -.6,
    y: 2,
    needs: ['tr_siphon'],
    action: 'spoof',
    lesson: 'identity',
  ),
  Ability(
    'tr_reroute',
    Branch.hacking,
    'Green Wave',
    'Signals change because you asked nicely.',
    cost: 3,
    x: .6,
    y: 2,
    needs: ['tr_flicker'],
    action: 'reroute',
    mods: {Mod.deliverySpeed: .1},
  ),
  Ability(
    'tr_black',
    Branch.hacking,
    'Lights Out',
    'One district. Eleven seconds. No witnesses.',
    cost: 6,
    keys: 2,
    x: 0,
    y: 3,
    needs: ['tr_spoof', 'tr_reroute'],
    action: 'blackout',
  ),
  // Vehicles
  Ability(
    'mo_lane',
    Branch.vehicles,
    'Back Lanes',
    'Drivers learn the alleys.',
    cost: 1,
    x: 0,
    y: 0,
    mods: {Mod.deliverySpeed: .15},
  ),
  Ability(
    'mo_haggle',
    Branch.vehicles,
    'Haggle Bot',
    'It never gets embarrassed.',
    cost: 2,
    x: -.6,
    y: 1,
    needs: ['mo_lane'],
    mods: {Mod.dealerDiscount: .15},
  ),
  Ability(
    'mo_relay',
    Branch.vehicles,
    'Hand-off Points',
    'Two drivers are faster than one.',
    cost: 2,
    x: .6,
    y: 1,
    needs: ['mo_lane'],
    mods: {Mod.deliverySpeed: .2},
  ),
  Ability(
    'mo_fleet',
    Branch.vehicles,
    'Fleet Account',
    'Fictional paperwork, real discount.',
    cost: 4,
    keys: 1,
    x: 0,
    y: 2,
    needs: ['mo_haggle', 'mo_relay'],
    mods: {Mod.dealerDiscount: .2, Mod.deliverySpeed: .15},
  ),
  // Scouting
  Ability(
    'fi_light',
    Branch.scouting,
    'Good Light',
    'Wait ten minutes. The picture gets better.',
    cost: 1,
    x: 0,
    y: 0,
    mods: {Mod.fieldBonus: .15},
  ),
  Ability(
    'fi_reach',
    Branch.scouting,
    'Long Lens',
    'Close enough counts.',
    cost: 2,
    x: -.6,
    y: 1,
    needs: ['fi_light'],
    mods: {Mod.scoutRange: 100},
  ),
  Ability(
    'fi_eye',
    Branch.scouting,
    'Trained Eye',
    'You start seeing the grid behind the street.',
    cost: 2,
    x: .6,
    y: 1,
    needs: ['fi_light'],
    mods: {Mod.fieldBonus: .2},
    lesson: 'framing',
  ),
  Ability(
    'fi_ghost',
    Branch.scouting,
    'City Memory',
    'Every place you visit teaches you the next one.',
    cost: 4,
    x: 0,
    y: 2,
    needs: ['fi_reach', 'fi_eye'],
    mods: {Mod.fieldBonus: .4, Mod.scoutRange: 150},
  ),
  // Followers
  Ability(
    'pr_ink',
    Branch.followers,
    'Wet Ink',
    'Post while it still smudges.',
    cost: 1,
    x: 0,
    y: 0,
    mods: {Mod.reachBonus: .2},
  ),
  Ability(
    'pr_tips',
    Branch.followers,
    'Tip Jar',
    'Turns out people will pay for the truth.',
    cost: 2,
    x: -.6,
    y: 1,
    needs: ['pr_ink'],
    mods: {Mod.scripBonus: .2},
  ),
  Ability(
    'pr_wheat',
    Branch.followers,
    'Wheatpaste',
    'The same poster on every wall.',
    cost: 2,
    x: .6,
    y: 1,
    needs: ['pr_ink'],
    mods: {Mod.reachBonus: .3},
  ),
  Ability(
    'pr_front',
    Branch.followers,
    'Front Page',
    'Nobody can say they did not see it.',
    cost: 4,
    keys: 1,
    x: 0,
    y: 2,
    needs: ['pr_tips', 'pr_wheat'],
    mods: {Mod.reachBonus: .5, Mod.scripBonus: .2},
  ),
  // Circuits
  Ability(
    'be_steady',
    Branch.circuits,
    'Steady Hands',
    'Breathe out, then solder.',
    cost: 1,
    x: 0,
    y: 0,
    mods: {Mod.breakerTime: 15},
  ),
  Ability(
    'be_probe',
    Branch.circuits,
    'Logic Probe',
    'It blinks at the wire you should have checked first.',
    cost: 2,
    x: -.6,
    y: 1,
    needs: ['be_steady'],
    mods: {Mod.breakerHints: 1},
  ),
  Ability(
    'be_salvage',
    Branch.circuits,
    'Salvage',
    'Strip the board before you leave.',
    cost: 2,
    x: .6,
    y: 1,
    needs: ['be_steady'],
    mods: {Mod.scripBonus: .15},
  ),
  Ability(
    'be_master',
    Branch.circuits,
    'Board Whisperer',
    'You hear the short before you see it.',
    cost: 4,
    x: 0,
    y: 2,
    needs: ['be_probe', 'be_salvage'],
    mods: {Mod.breakerTime: 20, Mod.breakerHints: 2},
    lesson: 'circuits',
  ),
];

final abilityById = {for (final a in abilities) a.id: a};
