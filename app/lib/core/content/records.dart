import '../model/world.dart';
import 'catalogue.dart';
import 'operations.dart';
import 'research.dart';

class Record {
  const Record(this.id, this.name, this.about, this.goal, this.progress, {this.scrip = 100});
  final String id, name, about;
  final int goal, scrip;
  final int Function(World w) progress;
}

/// Awards that only an app on the phone can bring.
final records = [
  for (final r in _all)
    if (asideOn || !_aside.contains(r.id)) r,
];

/// How many of them are earned.
int earnedRecords(World w) => records.where((r) => w.earned.contains(r.id)).length;

const _aside = {'r_streak', 'r_run', 'r_run2', 'r_hunt', 'r_duel', 'r_film'};

final _all = <Record>[
  Record('r_first', 'First Impression', 'Finish an operation', 1, (w) => w.opsDone.length),
  Record('r_five', 'Second Printing', 'Finish five operations', 5, (w) => w.opsDone.length, scrip: 300),
  Record(
    'r_all',
    'Sold Out',
    'Finish every operation',
    operations.length,
    (w) => w.opsDone.length,
    scrip: 2000,
  ),
  Record('r_nodes', 'Small Machines', 'Link five nodes', 5, (w) => w.nodes.length, scrip: 200),
  Record('r_swarm', 'Everything Hums', 'Link every node', 8, (w) => w.nodes.length, scrip: 800),
  Record('r_photo', 'Shutterbug', 'Take ten photos', 10, (w) => w.count('photoTaken'), scrip: 200),
  Record('r_photo2', 'Contact Sheet', 'Take fifty photos', 50, (w) => w.count('photoTaken'), scrip: 600),
  Record(
    'r_challenge',
    'Good Eye',
    'Finish six photo challenges',
    6,
    (w) => w.challengesDone.length,
    scrip: 400,
  ),
  Record('r_places', 'Out and About', 'Visit five places', 5, (w) => w.visited.length, scrip: 200),
  Record('r_places2', 'Knows the City', 'Visit twenty places', 20, (w) => w.visited.length, scrip: 1000),
  Record('r_boots', 'Boots on the Ground', 'Visit a landmark for real', 1, (w) => w.realVisits, scrip: 500),
  Record(
    'r_drop',
    'Special Delivery',
    'Take five deliveries',
    5,
    (w) => w.deliveries.where((d) => d.arrived).length,
    scrip: 300,
  ),
  Record('r_garage', 'Room for One More', 'Own five vehicles', 5, (w) => w.garage.length, scrip: 500),
  Record('r_rides', 'Meter Running', 'Drive ten passengers', 10, (w) => w.rides.length, scrip: 300),
  Record(
    'r_rides2',
    'Five Out of Five',
    'Get five stars on five rides',
    5,
    (w) => w.rides.where((r) => r.stars == 5).length,
    scrip: 500,
  ),
  Record('r_breaker', 'Closed Loop', 'Close ten circuits', 10, (w) => w.breakerSolved, scrip: 400),
  Record(
    'r_perfect',
    'No Wasted Moves',
    'Get three stars on five circuits',
    5,
    (w) => w.breakerStars.values.where((s) => s == 3).length,
    scrip: 500,
  ),
  Record('r_research', 'Well Read', 'Unlock ten abilities', 10, (w) => w.unlocked.length, scrip: 400),
  Record(
    'r_tree',
    'Nothing Left to Learn',
    'Unlock every ability',
    abilities.length,
    (w) => w.unlocked.length,
    scrip: 3000,
  ),
  Record('r_lessons', 'Paying Attention', 'Finish every lesson', 4, (w) => w.lessons.length, scrip: 300),
  Record('r_reach', 'Local Name', 'Reach 1,000 followers', 1000, (w) => w.reach, scrip: 300),
  Record('r_reach2', 'Front Page', 'Reach 10,000 followers', 10000, (w) => w.reach, scrip: 1500),
  Record('r_music', 'Side B', 'Play twenty tracks', 20, (w) => w.count('trackPlayed'), scrip: 200),
  Record(
    'r_streak',
    'Seven Stamps',
    'Collect every challenge on three days',
    3,
    (w) => w.dailies.entries.where((e) => !e.key.startsWith('w') && e.value.length >= 3).length,
    scrip: 500,
  ),
  Record(
    'r_run',
    'Good Shoes',
    'Run twenty kilometres in Street Run',
    20000,
    (w) => w.runs.fold(0, (n, e) => n + e.integer('metres')),
    scrip: 500,
  ),
  Record(
    'r_run2',
    'Out of Breath',
    'Finish a Street Run on your own feet',
    1,
    (w) => w.runs.where((e) => e.flag('real')).length,
    scrip: 600,
  ),
  Record(
    'r_hunt',
    'Nothing There',
    'Catch two hundred phantoms',
    200,
    (w) => w.hunts.fold(0, (n, e) => n + e.integer('hits')),
    scrip: 500,
  ),
  Record(
    'r_duel',
    'Best of Three',
    'Win five duels',
    5,
    (w) => w.duels.where((e) => e.flag('won')).length,
    scrip: 400,
  ),
  Record('r_film', 'Final Cut', 'Finish three films', 3, (w) => w.films, scrip: 300),
  Record('r_audit', 'Know Yourself', 'Run a privacy check', 1, (w) => w.count('auditDone'), scrip: 150),
];
