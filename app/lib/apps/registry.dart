import 'package:flutter/widgets.dart';

import 'breaker/breaker.dart';
import 'ops/ops.dart';
import 'research/research.dart';
import 'swarm/swarm.dart';
import 'trace/trace.dart';

/// The one place that knows every app. [sub] is the second part of the link.
Widget buildApp(String id, String? sub, Map<String, String> q) => switch (id) {
  'ops' => OpsApp(op: sub),
  'research' => ResearchApp(ability: sub),
  'trace' => TraceApp(entity: sub),
  'swarm' => const SwarmApp(),
  'breaker' => const BreakerApp(),
  _ => const SizedBox(),
};
