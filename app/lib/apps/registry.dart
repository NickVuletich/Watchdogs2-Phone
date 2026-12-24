import 'package:flutter/widgets.dart';

import 'atlas/atlas.dart';
import 'breaker/breaker.dart';
import 'cam/cam.dart';
import 'deck/deck.dart';
import 'earshot/earshot.dart';
import 'ops/ops.dart';
import 'research/research.dart';
import 'roll/roll.dart';
import 'scout/scout.dart';
import 'swarm/swarm.dart';
import 'trace/trace.dart';
import 'wheels/wheels.dart';

/// The one place that knows every app. [sub] is the second part of the link.
Widget buildApp(String id, String? sub, Map<String, String> q) => switch (id) {
  'ops' => OpsApp(op: sub),
  'research' => ResearchApp(ability: sub),
  'trace' => TraceApp(entity: sub),
  'swarm' => const SwarmApp(),
  'breaker' => const BreakerApp(),
  'atlas' => AtlasApp(place: q['place'], lat: _number(q['lat']), lon: _number(q['lon'])),
  'wheels' => WheelsApp(vehicle: sub, dest: q['dest'], lat: _number(q['lat']), lon: _number(q['lon'])),
  'scout' => const ScoutApp(),
  'cam' => CamApp(lens: q['lens']),
  'roll' => RollApp(photo: sub),
  'deck' => DeckApp(page: sub),
  'earshot' => const EarshotApp(),
  _ => const SizedBox(),
};

double? _number(String? s) => s == null ? null : double.tryParse(s);
