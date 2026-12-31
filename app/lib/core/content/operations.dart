import '../model/events.dart';

enum OpKind {
  story('Story'),
  side('Side job'),
  field('Field work');

  const OpKind(this.label);
  final String label;
}

/// One step of an operation. Finished automatically when a matching event
/// happens [count] times, or at once if it is already true.
class OpStep {
  const OpStep(this.text, this.on, {this.where = const {}, this.count = 1, this.route, this.place});
  final String text;
  final Ev on;
  final Map<String, Object?> where;
  final int count;

  /// Where the "Go" button leads.
  final String? route;

  /// Place to show on the map.
  final String? place;

  bool matches(GameEvent e) => e.type == on && where.entries.every((w) => e.data[w.key] == w.value);
}

class Operation {
  const Operation(
    this.id,
    this.name,
    this.kind,
    this.brief,
    this.steps,
    this.reward, {
    this.needs = const [],
    this.art = 1,
  });
  final String id, name, brief;
  final OpKind kind;
  final List<OpStep> steps;
  final Reward reward;
  final List<String> needs;
  final int art;
}

const operations = <Operation>[
  Operation(
    'op_wake',
    'Wake the Kiosks',
    OpKind.story,
    'The parking kiosks around Dolores Park run on factory passwords. Say hello, then give them something better to do.',
    [
      OpStep('Read Pica\'s message', Ev.messageReplied, where: {'thread': 'pica'}, route: '/app/crew'),
      OpStep(
        'Scan Parking Kiosk 12',
        Ev.traceAction,
        where: {'entity': 'kiosk12', 'action': 'scan'},
        route: '/app/ops/targets',
        place: 'dolores',
      ),
      OpStep(
        'Link it to your botnet',
        Ev.traceAction,
        where: {'entity': 'kiosk12', 'action': 'link'},
        route: '/app/ops/targets',
        place: 'dolores',
      ),
    ],
    Reward(signal: 120, points: 2, scrip: 200, reach: 40),
    art: 3,
  ),
  Operation(
    'op_change',
    'Exact Change',
    OpKind.story,
    'The kiosks have been overcharging by a few cents for months. Take the few cents back.',
    [
      OpStep(
        'Unlock Loose Change in Research',
        Ev.researchUnlocked,
        where: {'ability': 'tr_siphon'},
        route: '/app/research',
      ),
      OpStep(
        'Siphon Parking Kiosk 12',
        Ev.traceAction,
        where: {'entity': 'kiosk12', 'action': 'siphon'},
        route: '/app/ops/targets',
        place: 'dolores',
      ),
      OpStep('Tell the city on the feed', Ev.posted, route: '/app/scout/feed'),
    ],
    Reward(signal: 180, points: 2, scrip: 350, reach: 120),
    needs: ['op_wake'],
    art: 5,
  ),
  Operation(
    'op_flicker',
    'Bad Bulb',
    OpKind.story,
    'Billboard 88 watches everyone who looks at it. Give it something to blink about.',
    [
      OpStep(
        'Unlock Bad Bulb in Research',
        Ev.researchUnlocked,
        where: {'ability': 'tr_flicker'},
        route: '/app/research',
      ),
      OpStep(
        'Scan Billboard 88',
        Ev.traceAction,
        where: {'entity': 'billboard', 'action': 'scan'},
        route: '/app/ops/targets',
        place: 'cityhall',
      ),
      OpStep(
        'Flicker Billboard 88',
        Ev.traceAction,
        where: {'entity': 'billboard', 'action': 'flicker'},
        route: '/app/ops/targets',
        place: 'cityhall',
      ),
    ],
    Reward(signal: 220, points: 2, scrip: 300, reach: 180),
    needs: ['op_wake'],
    art: 8,
  ),
  Operation(
    'op_wave',
    'Green Wave',
    OpKind.story,
    'Market Street\'s signals favour high scores. For one evening, everybody gets a green.',
    [
      OpStep(
        'Unlock Green Wave in Research',
        Ev.researchUnlocked,
        where: {'ability': 'tr_reroute'},
        route: '/app/research',
      ),
      OpStep(
        'Link the Market St Signals',
        Ev.traceAction,
        where: {'entity': 'signal_mkt', 'action': 'link'},
        route: '/app/ops/targets',
        place: 'ferry',
      ),
      OpStep(
        'Reroute the signals',
        Ev.traceAction,
        where: {'entity': 'signal_mkt', 'action': 'reroute'},
        route: '/app/ops/targets',
        place: 'ferry',
      ),
      OpStep(
        'See it from the Ferry Building',
        Ev.placeVisited,
        where: {'place': 'ferry'},
        route: '/app/atlas?place=ferry',
        place: 'ferry',
      ),
    ],
    Reward(signal: 320, points: 3, scrip: 500, reach: 400),
    needs: ['op_change', 'op_flicker'],
    art: 13,
  ),
  Operation(
    'op_relay',
    'Relay 7',
    OpKind.story,
    'Everything the sensors see goes through one grey box. Get past the guard and get inside.',
    [
      OpStep(
        'Go to Meridian Relay 7',
        Ev.placeVisited,
        where: {'place': 'sim_relay'},
        route: '/app/atlas?place=sim_relay',
        place: 'sim_relay',
      ),
      OpStep(
        'Distract Tomas Quill',
        Ev.traceAction,
        where: {'entity': 'tomas', 'action': 'distract'},
        route: '/app/ops/targets',
        place: 'sim_relay',
      ),
      OpStep('Close any two circuits', Ev.breakerSolved, count: 2, route: '/app/ops/circuits'),
      OpStep(
        'Link Relay 7 Core',
        Ev.traceAction,
        where: {'entity': 'relay7', 'action': 'link'},
        route: '/app/ops/targets',
        place: 'sim_relay',
      ),
    ],
    Reward(signal: 480, points: 4, scrip: 800, keys: 1, reach: 700),
    needs: ['op_wave'],
    art: 21,
  ),
  Operation(
    'op_anselm',
    'The Architect',
    OpKind.story,
    'Ines Anselm wrote Halo\'s first line of code. She has been trying to quit ever since.',
    [
      OpStep(
        'Scan Dr. Ines Anselm',
        Ev.traceAction,
        where: {'entity': 'anselm', 'action': 'scan'},
        route: '/app/ops/targets',
        place: 'sim_tower',
      ),
      OpStep(
        'Send her a van at Pier Zero',
        Ev.deliveryArrived,
        where: {'dest': 'sim_dock'},
        route: '/app/wheels',
        place: 'sim_dock',
      ),
      OpStep(
        'Unlock Borrowed Name in Research',
        Ev.researchUnlocked,
        where: {'ability': 'tr_spoof'},
        route: '/app/research',
      ),
      OpStep(
        'Spoof her badge',
        Ev.traceAction,
        where: {'entity': 'anselm', 'action': 'spoof'},
        route: '/app/ops/targets',
        place: 'sim_tower',
      ),
    ],
    Reward(signal: 600, points: 4, scrip: 900, keys: 1, reach: 1200),
    needs: ['op_relay'],
    art: 34,
  ),
  Operation(
    'op_halo',
    'Eleven Seconds',
    OpKind.story,
    'Turn the score off. Not forever. Just long enough for everyone to notice the sky.',
    [
      OpStep(
        'Unlock Lights Out in Research',
        Ev.researchUnlocked,
        where: {'ability': 'tr_black'},
        route: '/app/research',
      ),
      OpStep(
        'Go to Halo Tower',
        Ev.placeVisited,
        where: {'place': 'sim_tower'},
        route: '/app/atlas?place=sim_tower',
        place: 'sim_tower',
      ),
      OpStep(
        'Black out Halo',
        Ev.traceAction,
        where: {'entity': 'halo', 'action': 'blackout'},
        route: '/app/ops/targets',
        place: 'sim_tower',
      ),
    ],
    Reward(signal: 1200, points: 6, scrip: 2500, keys: 1, reach: 6000),
    needs: ['op_anselm'],
    art: 55,
  ),
  Operation(
    'op_wheels',
    'Door to Door',
    OpKind.side,
    'Kern wants to know the drop system works. Order anything. Anywhere.',
    [
      OpStep('Reply to Kern', Ev.messageReplied, where: {'thread': 'kern'}, route: '/app/crew'),
      OpStep('Have a vehicle delivered', Ev.deliveryArrived, route: '/app/wheels'),
    ],
    Reward(signal: 100, scrip: 400, reach: 20),
    art: 4,
  ),
  Operation(
    'op_driver',
    'Meter Running',
    OpKind.side,
    'Kern lends you a car. The city lends you its passengers.',
    [
      OpStep('Finish two rides in Driver', Ev.rideDone, count: 2, route: '/app/driver'),
      OpStep('Get five stars from a passenger', Ev.rideDone, where: {'stars': 5}, route: '/app/driver'),
    ],
    Reward(signal: 160, points: 1, scrip: 300, reach: 60),
  ),
  Operation(
    'op_bench',
    'Bench Test',
    OpKind.side,
    'Moth keeps finding circuits in places circuits should not be.',
    [
      OpStep('Close three circuits', Ev.breakerSolved, count: 3, route: '/app/ops/circuits'),
      OpStep(
        'Finish the lesson on circuits',
        Ev.lessonDone,
        where: {'lesson': 'circuits'},
        route: '/app/guide',
      ),
    ],
    Reward(signal: 160, points: 1, scrip: 300),
    needs: ['op_wake'],
    art: 9,
  ),
  Operation(
    'op_swarm',
    'Strength in Numbers',
    OpKind.side,
    'Five small machines are worth more than one big one.',
    [
      OpStep(
        'Link five nodes',
        Ev.traceAction,
        where: {'action': 'link'},
        count: 5,
        route: '/app/ops/targets',
      ),
    ],
    Reward(signal: 200, points: 2, scrip: 300),
    needs: ['op_wake'],
    art: 17,
  ),
  Operation(
    'op_overcast',
    'Dead Air',
    OpKind.side,
    'Overcast Radio needs listeners, and somebody who can name a tune.',
    [
      OpStep('Play three tracks in Music', Ev.trackPlayed, count: 3, route: '/app/deck'),
      OpStep('Name a song with Song Finder', Ev.songIdentified, route: '/app/deck/find'),
    ],
    Reward(signal: 140, scrip: 250, reach: 90),
    art: 28,
  ),
  Operation(
    'op_proof',
    'Contact Sheet',
    OpKind.field,
    'Gutter needs pictures. True ones.',
    [
      OpStep('Take three photos', Ev.photoTaken, count: 3, route: '/app/cam'),
      OpStep('Finish two photo challenges', Ev.challengeDone, count: 2, route: '/app/scout'),
      OpStep('Post one on the city feed', Ev.posted, route: '/app/scout/feed'),
    ],
    Reward(signal: 220, points: 1, scrip: 300, reach: 250),
    art: 38,
  ),
  Operation(
    'op_high',
    'High Ground',
    OpKind.field,
    'See the whole grid before you touch it.',
    [
      OpStep(
        'Visit Twin Peaks',
        Ev.placeVisited,
        where: {'place': 'twinpeaks'},
        route: '/app/atlas?place=twinpeaks',
        place: 'twinpeaks',
      ),
      OpStep(
        'Visit Coit Tower',
        Ev.placeVisited,
        where: {'place': 'coit'},
        route: '/app/atlas?place=coit',
        place: 'coit',
      ),
      OpStep(
        'Visit Bernal Heights Summit',
        Ev.placeVisited,
        where: {'place': 'bernal'},
        route: '/app/atlas?place=bernal',
        place: 'bernal',
      ),
    ],
    Reward(signal: 300, points: 1, scrip: 250, keys: 1),
    art: 42,
  ),
  Operation(
    'op_walls',
    'Painted City',
    OpKind.field,
    'Some walls say more than the news.',
    [
      OpStep(
        'Visit Balmy Alley',
        Ev.placeVisited,
        where: {'place': 'balmy'},
        route: '/app/atlas?place=balmy',
        place: 'balmy',
      ),
      OpStep(
        'Visit the Tiled Steps',
        Ev.placeVisited,
        where: {'place': 'tiles'},
        route: '/app/atlas?place=tiles',
        place: 'tiles',
      ),
    ],
    Reward(signal: 180, points: 1, scrip: 200, reach: 80),
    art: 49,
  ),
];

final operationById = {for (final o in operations) o.id: o};
