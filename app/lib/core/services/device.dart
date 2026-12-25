import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef Power = ({int? level, bool charging});

/// Battery level, or null where the device does not say (simulators).
final powerProvider = StreamProvider<Power>((ref) async* {
  final b = Battery();
  Future<Power> read() async {
    try {
      final level = await b.batteryLevel, s = await b.batteryState;
      return (
        level: level < 0 ? null : level,
        charging: s == BatteryState.charging || s == BatteryState.full,
      );
    } on Object {
      return (level: null, charging: false);
    }
  }

  yield await read();
  // Now and then for the level, and at once when a charger goes in or out.
  final ask = StreamController<void>();
  final clock = Timer.periodic(const Duration(seconds: 30), (_) => ask.add(null));
  final plug = b.onBatteryStateChanged.listen((_) => ask.add(null), onError: (Object _) {});
  ref.onDispose(() {
    clock.cancel();
    unawaited(plug.cancel());
    unawaited(ask.close());
  });
  yield* ask.stream.asyncMap((_) => read());
});

enum Link { wifi, cell, wired, other, none }

final linkProvider = StreamProvider<Link>((ref) async* {
  Link of(List<ConnectivityResult> r) => r.contains(ConnectivityResult.wifi)
      ? Link.wifi
      : r.contains(ConnectivityResult.mobile)
      ? Link.cell
      : r.contains(ConnectivityResult.ethernet)
      ? Link.wired
      : r.isEmpty || r.contains(ConnectivityResult.none)
      ? Link.none
      : Link.other;
  try {
    yield of(await Connectivity().checkConnectivity());
    yield* Connectivity().onConnectivityChanged.map(of);
  } on Object {
    yield Link.other;
  }
});
