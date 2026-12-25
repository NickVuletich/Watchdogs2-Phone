import 'dart:math' as math;

import '../content/catalogue.dart';
import '../content/dailies.dart';
import '../content/entities.dart';
import '../content/places.dart';
import '../content/research.dart';
import '../content/vehicles.dart';
import '../model/events.dart';
import '../model/modifiers.dart';
import '../model/world.dart';
import 'game.dart';

/// Metres between two points on the ground.
double metresBetween(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0, d = math.pi / 180;
  final a =
      math.pow(math.sin((lat2 - lat1) * d / 2), 2) +
      math.cos(lat1 * d) * math.cos(lat2 * d) * math.pow(math.sin((lon2 - lon1) * d / 2), 2);
  return 2 * r * math.asin(math.sqrt(a));
}

/// Where vehicles start their drive.
final depot = placeById['sim_garage']!;

/// The rules a person can run into. Each returns null when it worked, or a
/// short reason that can be shown as it is.
extension GameActions on Game {
  World get _w => world;

  /// Why [a] cannot be unlocked now, or null.
  String? researchBlock(Ability a) {
    if (_w.unlocked.contains(a.id)) return 'Already unlocked';
    final missing = a.needs.where((n) => !_w.unlocked.contains(n)).map((n) => abilityById[n]!.name);
    if (missing.isNotEmpty) return 'Needs ${missing.join(' and ')}';
    if (a.lesson != null && !_w.lessons.contains(a.lesson)) return 'Finish its lesson in Guide first';
    if (_w.keys < a.keys) return 'Needs ${a.keys} key${a.keys == 1 ? '' : 's'}, you have ${_w.keys}';
    if (_w.points < a.cost) return 'Needs ${a.cost} points, you have ${_w.points}';
    return null;
  }

  Future<String?> unlock(Ability a) async {
    final no = researchBlock(a);
    if (no != null) return no;
    await perform(
      Draft(Ev.researchUnlocked, {
        'ability': a.id,
        'spendPoints': a.cost,
        if (a.keys > 0) 'spendKeys': a.keys,
        'reward': const Reward(signal: 20).toJson(),
      }, 'research:${a.id}'),
    );
    return null;
  }

  static const siphonWait = Duration(minutes: 10);

  String? traceBlock(Entity e, String action) {
    final w = _w, t = now;
    if (action != 'scan' && !w.scanned.contains(e.id)) return 'Scan it first';
    if (action == 'scan' && w.scanned.contains(e.id)) return 'Already scanned';
    if (action == 'link' && w.nodes.containsKey(e.id)) return 'Already in your botnet';
    if (w.level < e.level) return 'Needs level ${e.level}';
    if (!w.mods.actions.contains(action)) {
      final a = abilities.firstWhere((a) => a.action == action);
      return 'Unlock ${a.name} in Research';
    }
    if (action == 'siphon') {
      final last = w.actionTimes['${e.id}:siphon'];
      if (last != null && t.difference(last) < siphonWait) {
        return 'Empty. Try again in ${(siphonWait - t.difference(last)).inMinutes + 1} min';
      }
    }
    final cost = w.costOf(e, action, t);
    if (cost > w.cycleCap) return 'Needs $cost cycles. Your botnet holds ${w.cycleCap.floor()}';
    if (w.cycles(t) < cost) {
      final wait = ((cost - w.cycles(t)) / w.cycleRegen * 60).ceil();
      return 'Needs $cost cycles. Ready in ${wait < 60 ? '$wait s' : '${(wait / 60).ceil()} min'}';
    }
    return null;
  }

  Future<String?> trace(Entity e, String action) async {
    final no = traceBlock(e, action);
    if (no != null) return no;
    final m = _w.mods;
    final repeats = _w.actionCounts['${e.id}:$action'] ?? 0;
    const signal = {
      'scan': 8,
      'link': 25,
      'siphon': 15,
      'distract': 12,
      'flicker': 18,
      'reroute': 22,
      'spoof': 25,
      'blackout': 80,
    };
    final reward = Reward(
      signal: (signal[action]! / (repeats + 1)).round(),
      scrip: action == 'siphon' ? (e.scrip * (1 + m[Mod.scripBonus])).round() : 0,
    );
    await perform(
      Draft(Ev.traceAction, {
        'entity': e.id,
        'action': action,
        'cost': _w.costOf(e, action, now),
        'heat': actionCost[action]!.heat * (1 - m[Mod.heatShield]),
        'reward': reward.toJson(),
      }),
    );
    return null;
  }

  Future<void> unlink(Entity e) =>
      perform(Draft(Ev.traceAction, {'entity': e.id, 'action': 'unlink', 'cost': 0, 'heat': 0}));

  String? buyBlock(Vehicle v) {
    if (_w.garage.contains(v.id)) return 'Already yours';
    if (_w.level < v.level) return 'Needs level ${v.level}';
    final p = _w.priceOf(v);
    if (_w.scrip < p) return 'Needs $p scrip, you have ${_w.scrip}';
    return null;
  }

  Future<String?> buy(Vehicle v) async {
    final no = buyBlock(v);
    if (no != null) return no;
    await perform(Draft(Ev.vehicleBought, {'vehicle': v.id, 'spend': _w.priceOf(v)}, 'buy:${v.id}'));
    return null;
  }

  /// Time and fee for a delivery. Compressed so a drop takes 30 s to 3 min.
  ({int seconds, int fee, double metres}) quote(Vehicle v, double lat, double lon) {
    final metres = metresBetween(depot.lat, depot.lon, lat, lon);
    final m = _w.mods;
    final seconds = (25 + metres / (v.metresPerSecond * 3)) * (1 - math.min(.6, m[Mod.deliverySpeed]));
    final fee = (10 + metres / 250) * (1 - m[Mod.dealerDiscount]);
    return (seconds: seconds.clamp(20, 240).round(), fee: fee.round(), metres: metres);
  }

  String? deliveryBlock(Vehicle v, double lat, double lon) {
    if (!_w.garage.contains(v.id)) return 'You do not own it';
    if (_w.activeDelivery != null) return 'One delivery at a time';
    final f = quote(v, lat, lon).fee;
    if (_w.scrip < f) return 'The fee is $f scrip, you have ${_w.scrip}';
    return null;
  }

  Future<String?> requestDelivery(
    Vehicle v, {
    required String dest,
    required double lat,
    required double lon,
  }) async {
    final no = deliveryBlock(v, lat, lon);
    if (no != null) return no;
    final q = quote(v, lat, lon);
    await perform(
      Draft(Ev.deliveryRequested, {
        'vehicle': v.id,
        'from': depot.id,
        'dest': dest,
        'lat': lat,
        'lon': lon,
        'seconds': q.seconds,
        'spend': q.fee,
      }),
    );
    return null;
  }

  Future<void> cancelDelivery(Delivery d) => perform(
    Draft(Ev.deliveryCancelled, {
      'delivery': d.id,
      'reward': Reward(scrip: d.fee).toJson(),
    }, 'cancel:${d.id}'),
  );

  /// Marks deliveries whose time has come. Safe to call as often as you like.
  Future<void> settleDeliveries() async {
    for (final d in [..._w.deliveries]) {
      if (d.active && !d.arrives.isAfter(now)) {
        await perform(
          Draft(Ev.deliveryArrived, {
            'delivery': d.id,
            'dest': d.dest,
            'vehicle': d.vehicle,
            'reward': const Reward(signal: 15).toJson(),
          }, 'arrived:${d.id}'),
        );
      }
    }
  }

  static const visitWait = Duration(hours: 20);

  /// How close you have to be to check in, in metres.
  double get checkInRange => 120 + _w.mods[Mod.scoutRange];

  Future<String?> visit(Place p, {required bool sim}) async {
    final last = _w.visited[p.id];
    final fresh = last == null || now.difference(last) > visitWait;
    final bonus = 1 + _w.mods[Mod.fieldBonus];
    await perform(
      Draft(Ev.placeVisited, {
        'place': p.id,
        'sim': sim,
        if (fresh)
          'reward': Reward(
            signal: ((last == null ? (sim ? 25 : 80) : 10) * bonus).round(),
            scrip: last == null ? 20 : 0,
          ).toJson(),
      }),
    );
    return fresh ? null : 'Checked in. It pays again tomorrow';
  }

  /// How far [d] is, today or this week.
  int dailyProgress(Daily d, {required bool weekly}) {
    final t = now.toLocal(), from = weekly ? weekOf(t) : dayOf(t);
    return d.progress(_w.recent.where((e) => !e.at.toLocal().isBefore(from)));
  }

  bool dailyCollected(Daily d, {required bool weekly}) =>
      _w.dailies[weekly ? weekKey(now.toLocal()) : dayKey(now.toLocal())]?.contains(d.id) ?? false;

  /// Challenges that are done and wait to be collected.
  int get dailiesReady => [
    for (final (list, weekly) in [(dailiesOf(now.toLocal()), false), (weekliesOf(now.toLocal()), true)])
      for (final d in list)
        if (!dailyCollected(d, weekly: weekly) && dailyProgress(d, weekly: weekly) >= d.goal) d,
  ].length;

  /// Each day in a row adds a tenth, up to half as much again.
  double get streakBonus => math.min(.5, _w.streak(now.toLocal()) * .1);

  Future<Reward?> collect(Daily d, {required bool weekly}) async {
    if (dailyCollected(d, weekly: weekly) || dailyProgress(d, weekly: weekly) < d.goal) return null;
    final key = weekly ? weekKey(now.toLocal()) : dayKey(now.toLocal());
    final e = await perform(
      Draft(Ev.dailyDone, {
        'daily': d.id,
        'day': key,
        'reward': d.reward.scale(scrip: 1 + streakBonus).toJson(),
      }, 'daily:$key:${d.id}'),
    );
    return e?.reward;
  }

  /// A finished game pays for its score, up to a limit, so that one long
  /// evening does not empty App Shop.
  Reward scorePay(int score, {int per = 40, int most = 60}) =>
      Reward(signal: math.min(most ~/ 2, score ~/ (per * 2)), scrip: math.min(most, score ~/ per));

  String? installBlock(AppManifest a) {
    if (_w.isInstalled(a.id)) return 'Already installed';
    if (_w.level < a.level) return 'Needs level ${a.level}';
    if (_w.scrip < a.price) return 'Needs ${a.price} scrip, you have ${_w.scrip}';
    return null;
  }

  Future<String?> install(AppManifest a) async {
    final no = installBlock(a);
    if (no != null) return no;
    // Reinstalling something already paid for is free.
    final paid = _w.count('paid:${a.id}') > 0;
    await perform(Draft(Ev.moduleInstalled, {'app': a.id, if (!paid && a.price > 0) 'spend': a.price}));
    return null;
  }

  Future<void> post(String text, {String? photo}) {
    final m = _w.mods;
    final earlier = _w.userPosts.where((p) => now.difference(p.at).inHours < 1).length;
    final base = (photo == null ? 12 : 30) + math.sqrt(_w.reach) * .8;
    final reach = (base * (1 + m[Mod.reachBonus]) / (earlier + 1)).round();
    return perform(
      Draft(Ev.posted, {
        'text': text,
        'photo': ?photo,
        'reward': Reward(signal: (10 / (earlier + 1)).round(), reach: reach).toJson(),
      }),
    );
  }
}
