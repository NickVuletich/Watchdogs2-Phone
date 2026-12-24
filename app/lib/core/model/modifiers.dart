import 'package:flutter/foundation.dart';

/// Everything research and vehicles can change in the simulation.
enum Mod {
  /// Added to the swarm's maximum cycles.
  swarmCap,

  /// Added to cycles regained per minute.
  swarmRegen,

  /// Share taken off the cost of trace actions (0.2 = 20% cheaper).
  traceDiscount,

  /// Share of heat removed from every action.
  heatShield,

  /// Share taken off delivery time.
  deliverySpeed,

  /// Share taken off vehicle prices and delivery fees.
  dealerDiscount,

  /// Extra share of signal from photos and check-ins.
  fieldBonus,

  /// Extra share of reach from posts.
  reachBonus,

  /// Extra share of scrip from every source.
  scripBonus,

  /// Extra seconds in Breaker.
  breakerTime,

  /// Hints per Breaker puzzle.
  breakerHints,

  /// Check-in distance added, in metres.
  scoutRange,
}

@immutable
class Modifiers {
  const Modifiers(this._v, this.actions);
  final Map<Mod, double> _v;

  /// Trace actions unlocked by research.
  final Set<String> actions;

  double operator [](Mod m) => _v[m] ?? 0;
}
