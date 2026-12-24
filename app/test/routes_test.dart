import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/places.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/core/services/routes.dart';

void main() {
  final streets = Streets(File('assets/map/roads.bin').readAsBytesSync().buffer.asByteData());

  test('every place can be reached from the garage along streets', () {
    final watch = Stopwatch()..start();
    for (final p in places) {
      final r = streets.find((lat: depot.lat, lon: depot.lon), (lat: p.lat, lon: p.lon), drive: true);
      final straight = metresBetween(depot.lat, depot.lon, p.lat, p.lon);
      expect(r, isNotNull, reason: p.name);
      expect(r!.metres, greaterThanOrEqualTo(straight * .99), reason: p.name);
      expect(r.metres, lessThan(straight * 2 + 900), reason: '${p.name}: ${r.metres} for $straight');
    }
    debugPrint('${places.length} routes in ${watch.elapsedMilliseconds} ms, ${streets.size} junctions');
  });

  test('a known walk has a believable length', () {
    // Ferry Building to City Hall is 2.9 km in a straight line.
    final a = placeById['ferry']!, b = placeById['cityhall']!;
    final r = streets.find((lat: a.lat, lon: a.lon), (lat: b.lat, lon: b.lon))!;
    expect(r.metres, inInclusiveRange(2900, 3900));
    expect(r.along(0), r.points.first);
    expect(r.after(.5).length, lessThan(r.points.length));
  });

  test('far away gives no route', () {
    expect(streets.find((lat: 51.5, lon: -.1), (lat: 37.77, lon: -122.42)), isNull);
  });
}
