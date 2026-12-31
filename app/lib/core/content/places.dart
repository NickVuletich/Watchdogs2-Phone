/// Real public landmarks, used for exploration. Positions are approximate and
/// from general knowledge; check them before relying on them in the street.
class Place {
  const Place(this.id, this.name, this.kind, this.lat, this.lon, this.note, {this.fictional = false});
  final String id, name, kind, note;
  final double lat, lon;

  /// Exists only in the story. Always drawn with a SIM tag.
  final bool fictional;
}

const cityCentre = (lat: 37.7749, lon: -122.4194);

const places = <Place>[
  Place(
    'ferry',
    'Ferry Building',
    'Landmark',
    37.7955,
    -122.3937,
    'Clock tower at the foot of Market Street. Still keeps better time than the grid.',
  ),
  Place('coit', 'Coit Tower', 'Viewpoint', 37.8024, -122.4058, 'Murals inside, wind outside.'),
  Place('palace', 'Palace of Fine Arts', 'Landmark', 37.8029, -122.4484, 'Built to be temporary. Refused.'),
  Place('dolores', 'Dolores Park', 'Park', 37.7596, -122.4269, 'The whole skyline, free of charge.'),
  Place(
    'cityhall',
    'City Hall',
    'Landmark',
    37.7793,
    -122.4193,
    'The dome is taller than the one in Washington.',
  ),
  Place('twinpeaks', 'Twin Peaks', 'Viewpoint', 37.7544, -122.4477, 'Bring a jacket. Bring two.'),
  Place('alamo', 'Alamo Square', 'Park', 37.7763, -122.4327, 'Painted houses in front, towers behind.'),
  Place('lombard', 'Lombard Street', 'Street', 37.8021, -122.4187, 'Eight turns in one block.'),
  Place(
    'ballpark',
    'The Ballpark',
    'Landmark',
    37.7786,
    -122.3893,
    'Kayaks wait in the water behind right field.',
  ),
  Place('pagoda', 'Peace Pagoda', 'Landmark', 37.7850, -122.4298, 'Five concrete roofs in Japantown.'),
  Place(
    'deyoung',
    'de Young Museum',
    'Museum',
    37.7715,
    -122.4687,
    'The copper skin is slowly turning green.',
  ),
  Place(
    'conservatory',
    'Conservatory of Flowers',
    'Garden',
    37.7726,
    -122.4603,
    'A glasshouse older than most of the city.',
  ),
  Place('landsend', 'Lands End', 'Trail', 37.7878, -122.5055, 'Cypress, cliffs and shipwrecks.'),
  Place('oceanbeach', 'Ocean Beach', 'Beach', 37.7594, -122.5107, 'Where the avenues give up.'),
  Place('fortpoint', 'Fort Point', 'Landmark', 37.8106, -122.4770, 'A brick fort tucked under the bridge.'),
  Place('dragongate', 'Dragon Gate', 'Street', 37.7907, -122.4056, 'The front door of Chinatown.'),
  Place(
    'grace',
    'Grace Cathedral',
    'Landmark',
    37.7919,
    -122.4130,
    'There is a labyrinth on the floor. Walk it.',
  ),
  Place('pyramid', 'The Pyramid', 'Landmark', 37.7952, -122.4028, 'Redwoods grow at its feet.'),
  Place(
    'mission',
    'Mission Dolores',
    'Landmark',
    37.7644,
    -122.4270,
    'The oldest building still standing here.',
  ),
  Place('bernal', 'Bernal Heights Summit', 'Viewpoint', 37.7431, -122.4146, 'One hill, every direction.'),
  Place('tiles', 'Tiled Steps', 'Street art', 37.7562, -122.4733, '163 steps, sea to sky.'),
  Place('balmy', 'Balmy Alley', 'Street art', 37.7517, -122.4124, 'Murals on every garage door.'),
  Place(
    'cablecar',
    'Cable Car Museum',
    'Museum',
    37.7947,
    -122.4115,
    'The cables run right under your feet.',
  ),
  Place('explore', 'Exploratorium', 'Museum', 37.8014, -122.3973, 'Touch everything.'),
  // Story sites
  Place(
    'sim_press',
    'The Press Room',
    'Hideout',
    37.7601,
    -122.4148,
    'Basement of a closed copy shop. Smells of toner.',
    fictional: true,
  ),
  Place(
    'sim_relay',
    'Meridian Relay 7',
    'Target',
    37.7712,
    -122.4035,
    'Grey box, no windows, very good locks.',
    fictional: true,
  ),
  Place(
    'sim_garage',
    'Kern\'s Garage',
    'Ally',
    37.7489,
    -122.3890,
    'If it has wheels, it has been here.',
    fictional: true,
  ),
  Place(
    'sim_tower',
    'Halo Tower',
    'Target',
    37.7899,
    -122.3966,
    'Every score in the city is calculated on floor 31.',
    fictional: true,
  ),
  Place(
    'sim_dock',
    'Pier Zero',
    'Drop point',
    37.7739,
    -122.3856,
    'Not on any map. Except this one.',
    fictional: true,
  ),
];

final placeById = {for (final p in places) p.id: p};
final landmarks = [
  for (final p in places)
    if (!p.fictional) p,
];

/// Photo challenges. Finished by taking a photo with the matching filter or
/// while checked in at a matching place.
class Challenge {
  const Challenge(
    this.id,
    this.name,
    this.about, {
    this.filter,
    this.kind,
    this.hours,
    required this.signal,
    this.scrip = 0,
  });
  final String id, name, about;
  final String? filter, kind;

  /// Allowed hours of the day, start inclusive and end exclusive.
  final (int, int)? hours;
  final int signal, scrip;
}

const challenges = <Challenge>[
  Challenge('ch_first', 'Proof Sheet', 'Take any photo.', signal: 40, scrip: 50),
  Challenge(
    'ch_dots',
    'Four Colour',
    'Take a photo with the Halftone filter.',
    filter: 'halftone',
    signal: 60,
    scrip: 80,
  ),
  Challenge(
    'ch_mono',
    'Photocopier',
    'Take a photo with the Xerox filter.',
    filter: 'xerox',
    signal: 60,
    scrip: 80,
  ),
  Challenge(
    'ch_duo',
    'Two Plates',
    'Take a photo with the Duotone filter.',
    filter: 'duotone',
    signal: 60,
    scrip: 80,
  ),
  Challenge(
    'ch_view',
    'High Ground',
    'Take a photo while at a viewpoint.',
    kind: 'Viewpoint',
    signal: 120,
    scrip: 150,
  ),
  Challenge(
    'ch_art',
    'On the Wall',
    'Take a photo while at street art.',
    kind: 'Street art',
    signal: 120,
    scrip: 150,
  ),
  Challenge(
    'ch_park',
    'Off the Clock',
    'Take a photo while in a park.',
    kind: 'Park',
    signal: 100,
    scrip: 120,
  ),
  Challenge(
    'ch_night',
    'After Hours',
    'Take a photo between 9 pm and 4 am.',
    hours: (21, 4),
    signal: 100,
    scrip: 120,
  ),
  Challenge(
    'ch_dawn',
    'First Edition',
    'Take a photo between 5 and 8 am.',
    hours: (5, 8),
    signal: 140,
    scrip: 160,
  ),
];
