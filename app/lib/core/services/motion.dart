import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

final _phone = Platform.isIOS || Platform.isAndroid;

typedef Push = ({double x, double y, double z});

/// Which way is down, about 30 times a second. Empty where there is no sensor.
final gravityProvider = StreamProvider.autoDispose<Push>((ref) async* {
  if (!_phone) return;
  try {
    yield* accelerometerEventStream(samplingPeriod: const Duration(milliseconds: 33))
        .map((e) => (x: e.x, y: e.y, z: e.z));
  } on Object {
    // No sensor here. Whoever listens keeps its resting state.
  }
});

/// How fast the phone turns round its own axes, in radians a second.
final spinProvider = StreamProvider.autoDispose<Push>((ref) async* {
  if (!_phone) return;
  try {
    yield* gyroscopeEventStream(samplingPeriod: const Duration(milliseconds: 16))
        .map((e) => (x: e.x, y: e.y, z: e.z));
  } on Object {
    // No sensor here.
  }
});

/// Steps and metres since somebody began to listen. Empty where nothing counts.
final stepsProvider = StreamProvider.autoDispose<({int steps, double metres})>((ref) async* {
  if (!Platform.isIOS) return;
  try {
    yield* const EventChannel('halftone/steps').receiveBroadcastStream().map((e) {
      final m = e as Map<Object?, Object?>;
      return (steps: (m['steps']! as num).toInt(), metres: (m['metres']! as num).toDouble());
    });
  } on Object {
    // Not on this phone, or not allowed. The page leaves the number out.
  }
});

/// How far the phone leans to the side, in radians, held upright.
/// Null when it lies flat, where the question has no answer.
double? leanOf(Push g) {
  final flat = g.z.abs() > 8.6;
  return flat ? null : math.atan2(g.x, g.y);
}
