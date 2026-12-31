import 'dart:math' as math;

import '../content/catalogue.dart';
import '../content/dailies.dart';
import '../content/entities.dart';
import '../content/operations.dart';
import '../content/people.dart';
import '../content/places.dart';
import '../content/research.dart';
import '../content/vehicles.dart';
import 'events.dart';
import 'modifiers.dart';

class Delivery {
  Delivery(
    this.id,
    this.vehicle,
    this.from,
    this.dest,
    this.lat,
    this.lon,
    this.requested,
    this.arrives,
    this.fee,
  );
  final String id, vehicle, from, dest;
  final double lat, lon;
  final DateTime requested, arrives;
  final int fee;
  bool arrived = false, cancelled = false;

  bool get active => !arrived && !cancelled;

  double progress(DateTime now) {
    final total = arrives.difference(requested).inMilliseconds;
    if (total <= 0) return 1;
    return (now.difference(requested).inMilliseconds / total).clamp(0.0, 1.0);
  }
}

/// A finished ride with a passenger.
class RideLog {
  const RideLog(this.id, this.rider, this.from, this.to, this.stars, this.pay, this.at);
  final String id, rider, from, to;
  final int stars, pay;
  final DateTime at;
}

class UserPost {
  UserPost(this.id, this.text, this.photo, this.at, this.reach);
  final String id, text;
  final String? photo;
  final DateTime at;
  final int reach;

  /// Likes arrive over about two hours, then stop. Same answer every time.
  int likes(DateTime now) {
    final minutes = now.difference(at).inSeconds / 60;
    if (minutes <= 0) return 0;
    return (reach * .8 * (1 - math.exp(-minutes / 25))).round();
  }
}

class Goal {
  Goal(this.id, this.name, this.steps) : done = List.filled(steps.length, false);
  final String id, name;
  final List<String> steps;
  final List<bool> done;
  bool get finished => done.every((d) => d);
}

class Notice {
  Notice(this.id, this.app, this.title, this.body, this.at, {this.route, this.quiet = false});
  final String id, app, title, body;
  final String? route;
  final DateTime at;

  /// Goes to the notification centre without a banner.
  final bool quiet;
  bool read = false;
}

/// The whole simulated world, rebuilt by replaying every saved event.
/// Only [apply] changes it. It never reads the clock or the disk.
class World {
  /// When this simulation began.
  DateTime started = DateTime.fromMillisecondsSinceEpoch(0);

  // Wallet
  int signal = 0, scrip = 0, keys = 0, reach = 0;
  int _bonusPoints = 0, _spentPoints = 0;

  // Research
  final unlocked = <String>{};
  final lessons = <String>{};

  // Operations
  String? tracked;
  final opSteps = <String, int>{}; // finished steps
  final opCounts = <String, int>{}; // progress inside the current step
  final opsDone = <String, DateTime>{};
  final goals = <Goal>[];

  // Swarm and trace
  final nodes = <String, DateTime>{};
  final scanned = <String>{};
  final actionTimes = <String, DateTime>{}; // 'entity:action' -> last time
  final actionCounts = <String, int>{};
  double _cycles = 40, _heat = 0;
  DateTime _cyclesAt = DateTime.fromMillisecondsSinceEpoch(0);
  final log = <GameEvent>[]; // newest last

  // Vehicles
  final garage = <String>{};
  final favourites = <String>{};
  String? riding;
  final deliveries = <Delivery>[];
  final rides = <RideLog>[]; // newest last

  // Field
  final visited = <String, DateTime>{};
  int realVisits = 0;
  final challengesDone = <String>{};

  // Social
  final userPosts = <UserPost>[];
  final liked = <String>{};
  final following = <String>{'pica', 'gutter'};
  final readMessages = <String>{};
  final replies = <String, int>{}; // message id -> choice

  // Apps
  final installed = <String>{};
  final paused = <String>{};

  // Rest
  int breakerSolved = 0;
  final breakerStars = <int, int>{};
  final earned = <String>{};
  final notices = <Notice>[]; // newest last
  final songs = <GameEvent>[];
  final _counts = <String, int>{};

  /// What happened in the last eight days, for the daily challenges.
  final recent = <GameEvent>[];

  /// Collected challenges by day or week: '2026-06-01' -> ids.
  final dailies = <String, Set<String>>{};
  final runs = <GameEvent>[], hunts = <GameEvent>[], duels = <GameEvent>[];
  int films = 0;
  int _announcedLevel = 1;

  int count(String type) => _counts[type] ?? 0;

  // ---------------------------------------------------------------- derived

  static int signalFor(int level) => 40 * (level - 1) * level;

  int get level {
    var l = 1;
    while (signal >= signalFor(l + 1)) {
      l++;
    }
    return l;
  }

  int get announcedLevel => _announcedLevel;

  double get levelProgress {
    final a = signalFor(level), b = signalFor(level + 1);
    return (signal - a) / (b - a);
  }

  /// One point per level gained, plus rewards, minus what was spent.
  int get points => level - 1 + _bonusPoints - _spentPoints;

  Modifiers get mods {
    final v = <Mod, double>{};
    final actions = <String>{'scan', 'link', 'distract'};
    for (final id in unlocked) {
      final a = abilityById[id];
      if (a == null) continue;
      a.mods.forEach((k, x) => v[k] = (v[k] ?? 0) + x);
      if (a.action != null) actions.add(a.action!);
    }
    return Modifiers(v, actions);
  }

  double get cycleCap =>
      40 + mods[Mod.swarmCap] + nodes.keys.fold(0.0, (s, n) => s + (entityById[n]?.cap ?? 0));

  /// Cycles regained per minute.
  double get cycleRegen =>
      10 + mods[Mod.swarmRegen] + nodes.keys.fold(0.0, (s, n) => s + (entityById[n]?.regen ?? 0));

  double cycles(DateTime now) => math.min(
    cycleCap,
    _cycles + math.max(0, now.difference(_cyclesAt).inMilliseconds) / 60000 * cycleRegen,
  );

  /// 0 to 100. Falls three points a minute.
  double heat(DateTime now) =>
      math.max(0, _heat - math.max(0, now.difference(_cyclesAt).inMilliseconds) / 60000 * 3);

  int costOf(Entity e, String action, DateTime now) {
    final base = actionCost[action]!.cycles + e.guard;
    final hot = heat(now) > 80 ? 2 : 1;
    return math.max(1, (base * (1 - mods[Mod.traceDiscount]) * hot).round());
  }

  int priceOf(Vehicle v) => (v.price * (1 - mods[Mod.dealerDiscount])).round();

  bool isInstalled(String app) => installed.contains(app);
  bool canOpen(String app) => installed.contains(app) && !paused.contains(app);

  /// Average stars from passengers, or null before the first ride.
  double? get driverRating => rides.isEmpty ? null : rides.fold(0, (s, r) => s + r.stars) / rides.length;

  Delivery? get activeDelivery {
    for (final d in deliveries.reversed) {
      if (d.active) return d;
    }
    return null;
  }

  /// Days in a row with all three challenges collected, up to [today]. Today
  /// itself still counts as open.
  int streak(DateTime today) {
    var n = 0, d = dayOf(today);
    bool full(DateTime d) => (dailies[dayKey(d)]?.length ?? 0) >= 3;
    if (full(d)) n++;
    for (d = DateTime(d.year, d.month, d.day - 1); full(d); d = DateTime(d.year, d.month, d.day - 1)) {
      n++;
    }
    return n;
  }

  /// The highest [field] of [of], optionally of one [course].
  int best(List<GameEvent> of, String field, {String? course}) => of
      .where((e) => course == null || e.str('course') == course)
      .fold(0, (n, e) => math.max(n, e.integer(field)));

  int get unread => notices.where((n) => !n.read).length;

  bool opAvailable(Operation o) => !opsDone.containsKey(o.id) && o.needs.every(opsDone.containsKey);

  int stepOf(Operation o) => opSteps[o.id] ?? 0;

  OpStep? currentStep(Operation o) => stepOf(o) < o.steps.length ? o.steps[stepOf(o)] : null;

  double progressOf(Operation o) {
    if (opsDone.containsKey(o.id)) return 1;
    final s = currentStep(o);
    final part = s == null ? 0.0 : (opCounts[o.id] ?? 0) / s.count;
    return (stepOf(o) + part) / o.steps.length;
  }

  // ------------------------------------------------------------------ apply

  void apply(GameEvent e) {
    _counts[e.type.name] = count(e.type.name) + 1;
    final r = e.reward;
    signal += r.signal;
    scrip += r.scrip - e.integer('spend');
    keys += r.keys - e.integer('spendKeys');
    reach += r.reach;
    _bonusPoints += r.points;
    recent
      ..add(e)
      ..removeWhere((o) => e.at.difference(o.at).inDays >= 8);

    switch (e.type) {
      case Ev.gameStarted:
        started = _cyclesAt = e.at;
        garage.add('gnat');
        riding = 'gnat';
        for (final a in catalogue) {
          if (a.preinstalled) installed.add(a.id);
        }
        tracked = operations.first.id;
        _notify(e, 'crew', 'New message', 'Pica: You found the phone.', '/app/crew/pica');
      case Ev.opTracked:
        tracked = e.data['op'] as String?;
      case Ev.opDone:
        final o = operationById[e.str('op')];
        opsDone[e.str('op')] = e.at;
        if (tracked == e.str('op')) tracked = _nextOp();
        if (o != null) {
          _notify(e, 'ops', '${o.name}: done', r.label, '/app/ops/${o.id}');
          for (final MapEntry(key: who, value: thread) in threads.entries) {
            for (final m in thread) {
              if (m.after != o.id) continue;
              _notify(e, 'crew', personById[who]!.name, m.text, '/app/crew/$who', part: m.id);
            }
          }
        }
      case Ev.goalCreated:
        goals.add(Goal(e.id, e.str('name'), (e.data['steps']! as List).cast<String>()));
      case Ev.goalStep:
        final g = goals.where((g) => g.id == e.str('goal')).firstOrNull;
        final i = e.integer('step');
        if (g != null && i < g.done.length) g.done[i] = e.flag('done');
      case Ev.goalRemoved:
        goals.removeWhere((g) => g.id == e.str('goal'));
      case Ev.researchUnlocked:
        unlocked.add(e.str('ability'));
        _spentPoints += e.integer('spendPoints');
      case Ev.lessonDone:
        lessons.add(e.str('lesson'));
      case Ev.traceAction:
        _applyTrace(e);
      case Ev.breakerSolved:
        breakerSolved++;
        final l = e.integer('level');
        breakerStars[l] = math.max(breakerStars[l] ?? 0, e.integer('stars'));
      case Ev.vehicleBought:
        garage.add(e.str('vehicle'));
      case Ev.vehicleEquipped:
        riding = e.str('vehicle');
      case Ev.vehicleFavourite:
        _toggle(favourites, e.str('vehicle'), e.flag('on'));
      case Ev.deliveryRequested:
        deliveries.add(
          Delivery(
            e.id,
            e.str('vehicle'),
            e.str('from'),
            e.str('dest'),
            e.number('lat'),
            e.number('lon'),
            e.at,
            e.at.add(Duration(seconds: e.integer('seconds'))),
            e.integer('spend'),
          ),
        );
      case Ev.deliveryArrived:
        final d = deliveries.where((d) => d.id == e.str('delivery')).firstOrNull;
        if (d != null) {
          d.arrived = true;
          riding = d.vehicle;
          _notify(
            e,
            'wheels',
            '${vehicleById[d.vehicle]?.name} has arrived',
            d.dest == 'here'
                ? 'Waiting where you called it'
                : 'Waiting at ${placeById[d.dest]?.name ?? 'your pin'}',
            '/app/wheels',
          );
        }
      case Ev.deliveryCancelled:
        deliveries.where((d) => d.id == e.str('delivery')).firstOrNull?.cancelled = true;
      case Ev.rideDone:
        rides.add(
          RideLog(
            e.str('ride'),
            e.str('rider'),
            e.str('from'),
            e.str('to'),
            e.integer('stars'),
            r.scrip,
            e.at,
          ),
        );
      case Ev.dailyDone:
        (dailies[e.str('day')] ??= {}).add(e.str('daily'));
        final d = dailyById[e.str('daily')];
        if (d != null) _notify(e, 'tasks', 'Collected: ${d.name}', r.label, '/app/tasks', quiet: true);
      case Ev.runDone:
        runs.add(e);
      case Ev.huntDone:
        hunts.add(e);
      case Ev.duelDone:
        duels.add(e);
      case Ev.filmMade:
        films++;
      case Ev.placeVisited:
        visited[e.str('place')] = e.at;
        if (!e.flag('sim')) realVisits++;
        final p = placeById[e.str('place')];
        if (p != null) {
          _notify(
            e,
            'atlas',
            'Checked in: ${p.name}',
            r.isEmpty ? p.note : r.label,
            '/app/atlas?place=${p.id}',
            quiet: true,
          );
        }
      case Ev.photoTaken || Ev.photoDeleted || Ev.trackPlayed || Ev.auditDone || Ev.sceneRun || Ev.testGrant:
        break;
      case Ev.challengeDone:
        challengesDone.add(e.str('challenge'));
        final c = challenges.where((c) => c.id == e.str('challenge')).firstOrNull;
        if (c != null) {
          _notify(e, 'scout', 'Challenge done: ${c.name}', r.label, '/app/scout');
        }
      case Ev.posted:
        userPosts.add(UserPost(e.id, e.str('text'), e.data['photo'] as String?, e.at, r.reach));
      case Ev.liked:
        _toggle(liked, e.str('post'), e.flag('on'));
      case Ev.followed:
        _toggle(following, e.str('person'), e.flag('on'));
      case Ev.moduleInstalled:
        // An app that has moved brings the one it lives in now.
        final moved = movedApps[e.str('app')]?.app, id = moved ?? e.str('app'), a = appById[id];
        // Paid is paid, also for an app that is set aside.
        if (a == null) {
          if (asideApps.contains(id)) _counts['paid:$id'] = 1;
          break;
        }
        installed.add(id);
        _counts['paid:$id'] = 1;
        paused.remove(id);
        if (moved == null) {
          _notify(e, 'depot', '${a.name} is ready', 'Added to your home screen', '/app/${a.id}', quiet: true);
        }
      case Ev.moduleRemoved:
        installed.remove(e.str('app'));
        paused.remove(e.str('app'));
      case Ev.moduleToggled:
        if (appById.containsKey(e.str('app'))) _toggle(paused, e.str('app'), !e.flag('on'));
      case Ev.messageRead:
        readMessages.add(e.str('message'));
      case Ev.messageReplied:
        readMessages.add(e.str('message'));
        replies[e.str('message')] = e.integer('choice');
      case Ev.songIdentified:
        songs.add(e);
      case Ev.recordEarned:
        earned.add(e.str('record'));
        _notify(e, 'ops', 'Award: ${e.str('name')}', r.label, '/app/ops/awards', quiet: true);
      case Ev.levelUp:
        _announcedLevel = e.integer('level');
        // Several levels at once are one piece of news.
        final before = notices.where((n) => !n.read && n.app == 'research' && n.title.startsWith('Level '));
        final more = before.fold(1, (n, o) => n + (int.tryParse(o.body.split(' ').first) ?? 1));
        notices.removeWhere(before.toSet().contains);
        _notify(
          e,
          'research',
          'Level ${e.integer('level')}',
          '+$more research point${more == 1 ? '' : 's'}',
          '/app/research',
        );
      case Ev.noticesRead:
        for (final n in notices) {
          n.read = true;
        }
      case Ev.noticeCleared:
        final id = e.data['notice'];
        notices.removeWhere((n) => id == null || n.id == id);
    }
    _advanceOps(e);
  }

  void _applyTrace(GameEvent e) {
    final entity = e.str('entity'), action = e.str('action');
    final now = e.at;
    final h = heat(now), c = cycles(now);
    _heat = math.min(100, h + e.number('heat'));
    _cycles = math.max(0, c - e.integer('cost'));
    _cyclesAt = now;
    if (action == 'scan') scanned.add(entity);
    if (action == 'link') nodes[entity] = now;
    if (action == 'unlink') nodes.remove(entity);
    final key = '$entity:$action';
    actionTimes[key] = now;
    actionCounts[key] = (actionCounts[key] ?? 0) + 1;
    log.add(e);
    if (log.length > 200) log.removeAt(0);
  }

  /// Moves every available operation forward, including steps already true.
  void _advanceOps(GameEvent e) {
    for (final o in operations) {
      if (!opAvailable(o)) continue;
      var step = currentStep(o);
      if (step != null && step.matches(e)) {
        opCounts[o.id] = (opCounts[o.id] ?? 0) + 1;
        if (opCounts[o.id]! >= step.count) {
          opSteps[o.id] = stepOf(o) + 1;
          opCounts[o.id] = 0;
        }
      }
      for (step = currentStep(o); step != null && _alreadyTrue(step); step = currentStep(o)) {
        opSteps[o.id] = stepOf(o) + 1;
        opCounts[o.id] = 0;
      }
    }
  }

  /// Lasting facts count even if they happened before the operation opened.
  bool _alreadyTrue(OpStep s) {
    final w = s.where;
    return switch (s.on) {
      Ev.researchUnlocked => unlocked.contains(w['ability']),
      Ev.lessonDone => lessons.contains(w['lesson']),
      Ev.messageReplied => replies.keys.any((m) => m.startsWith(w['thread']! as String)),
      Ev.traceAction when w['action'] == 'scan' => scanned.contains(w['entity']),
      Ev.traceAction when w['action'] == 'link' && w['entity'] != null => nodes.containsKey(w['entity']),
      Ev.traceAction when w['action'] == 'link' => nodes.length >= s.count,
      Ev.challengeDone => challengesDone.length >= s.count,
      _ => false,
    };
  }

  String? _nextOp() {
    for (final o in operations) {
      if (opAvailable(o)) return o.id;
    }
    return null;
  }

  void _toggle(Set<String> set, String id, bool on) => on ? set.add(id) : set.remove(id);

  void _notify(
    GameEvent e,
    String app,
    String title,
    String body,
    String route, {
    bool quiet = false,
    String? part,
  }) {
    if (!appById.containsKey(app)) return;
    notices.add(
      Notice(part == null ? e.id : '${e.id}:$part', app, title, body, e.at, route: route, quiet: quiet),
    );
    if (notices.length > 60) notices.removeAt(0);
  }
}
