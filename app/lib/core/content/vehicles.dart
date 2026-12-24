import 'package:flutter/painting.dart';

import '../../design/tokens.dart';

enum Body { scooter, bike, hatch, coupe, van, truck, sedan, buggy }

class Vehicle {
  const Vehicle(
    this.id,
    this.name,
    this.maker,
    this.kind,
    this.body,
    this.color, {
    required this.price,
    required this.speed,
    required this.range,
    required this.quiet,
    required this.level,
    required this.about,
  });
  final String id, name, maker, kind, about;
  final Body body;
  final Color color;
  final int price, level;

  /// 0 to 100. [speed] also sets how fast you travel in the simulation.
  final int speed, range, quiet;

  double get metresPerSecond => 8 + speed * .32;
}

const vehicleKinds = ['Two wheels', 'City', 'Work', 'Fast'];

/// Original, fictional vehicles.
const vehicles = <Vehicle>[
  Vehicle(
    'gnat',
    'Gnat',
    'Pollen',
    'Two wheels',
    Body.scooter,
    Hue.tide,
    price: 0,
    speed: 18,
    range: 35,
    quiet: 92,
    level: 1,
    about: 'Shared scooter with the sharing part removed.',
  ),
  Vehicle(
    'courier',
    'Courier 3',
    'Pollen',
    'Two wheels',
    Body.bike,
    Hue.brass,
    price: 650,
    speed: 42,
    range: 58,
    quiet: 64,
    level: 2,
    about: 'Built for people who are paid by the envelope.',
  ),
  Vehicle(
    'margin',
    'Margin',
    'Folio',
    'City',
    Body.hatch,
    Hue.amber,
    price: 900,
    speed: 38,
    range: 66,
    quiet: 70,
    level: 2,
    about: 'Parks where other cars only dream.',
  ),
  Vehicle(
    'serif',
    'Serif',
    'Folio',
    'City',
    Body.sedan,
    Hue.dusk,
    price: 1600,
    speed: 52,
    range: 74,
    quiet: 62,
    level: 4,
    about: 'So ordinary that witnesses describe it differently every time.',
  ),
  Vehicle(
    'bleed',
    'Bleed',
    'Folio',
    'Fast',
    Body.coupe,
    Hue.flare,
    price: 4200,
    speed: 88,
    range: 48,
    quiet: 22,
    level: 7,
    about: 'Printed past the edge on purpose.',
  ),
  Vehicle(
    'ream',
    'Ream 500',
    'Haulmark',
    'Work',
    Body.van,
    Hue.paper,
    price: 1400,
    speed: 34,
    range: 70,
    quiet: 48,
    level: 3,
    about: 'Holds a printing press. We checked.',
  ),
  Vehicle(
    'platen',
    'Platen',
    'Haulmark',
    'Work',
    Body.truck,
    Hue.leaf,
    price: 2600,
    speed: 40,
    range: 88,
    quiet: 18,
    level: 5,
    about: 'Slow to start. Impossible to stop.',
  ),
  Vehicle(
    'dune',
    'Dogear',
    'Haulmark',
    'Fast',
    Body.buggy,
    Hue.brass,
    price: 3100,
    speed: 72,
    range: 52,
    quiet: 30,
    level: 6,
    about: 'No doors, no roof, no regrets.',
  ),
  Vehicle(
    'kerning',
    'Kerning GT',
    'Overprint',
    'Fast',
    Body.coupe,
    Hue.tide,
    price: 7800,
    speed: 100,
    range: 60,
    quiet: 34,
    level: 10,
    about: 'The space between you and everyone else.',
  ),
];

final vehicleById = {for (final v in vehicles) v.id: v};
