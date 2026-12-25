import 'dart:async';
import 'dart:io';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../content/places.dart';
import '../content/vehicles.dart';
import '../model/events.dart';
import 'game.dart';
import 'native.dart';
import 'prefs.dart';

final alertsProvider = Provider<Alerts>(Alerts.new);

const _places = MethodChannel('halftone/places');

/// ios/Runner/Clock.swift. Also knows the name of the time zone.
const alarmChannel = MethodChannel('halftone/alarms');

/// This phone can watch a place for you.
final arrivalsHereProvider = FutureProvider<bool>(
  (_) async => await native<bool>(_places, 'clear', {'id': 0}) != null,
);

bool _zoned = false;

/// Loads the time zones and finds the one of this device.
Future<void> loadZones() async {
  if (_zoned) return;
  _zoned = true;
  tz.initializeTimeZones();
  try {
    final name = await native<String>(alarmChannel, 'zone');
    if (name != null) tz.setLocalLocation(tz.getLocation(name));
  } on Object {
    // Times still come out right. Only a change of the clocks would not.
  }
}

/// System notifications for things that finish while the app is closed.
class Alerts {
  Alerts(this._ref);
  final Ref _ref;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  final _seen = <String>[];

  bool get _inFront => SchedulerBinding.instance.lifecycleState == AppLifecycleState.resumed;
  int _number(String key) => key.hashCode & 0x7fffffff;

  /// Removes alerts about things the user can now see in the app.
  Future<void> tidy() async {
    final done = [..._seen];
    _seen.clear();
    for (final id in done) {
      await drop(id);
    }
  }

  StreamSubscription<GameEvent>? _sub;

  /// Opens the route of a tapped alert.
  void Function(String route)? onOpen;

  void listen() {
    _sub ??= _ref.read(eventStreamProvider).listen(_on);
    _ref.onDispose(() => _sub?.cancel());
  }

  /// Shows the system question. Only called when the user turns alerts on.
  Future<bool> allow() async {
    try {
      await loadZones();
      _ready =
          await _plugin.initialize(
            settings: const InitializationSettings(
              iOS: DarwinInitializationSettings(),
              macOS: DarwinInitializationSettings(),
              android: AndroidInitializationSettings('@mipmap/ic_launcher'),
            ),
            onDidReceiveNotificationResponse: (r) {
              if (r.payload case final route?) onOpen?.call(route);
            },
          ) ??
          false;
      return _ready;
    } on Object {
      return false;
    }
  }

  /// Follows the alert that started the app, and hears taps on later ones.
  /// Asks nothing: the user already allowed alerts.
  Future<void> resume() async {
    if (!_ref.read(prefsProvider).systemAlerts || !await allow()) return;
    try {
      final from = await _plugin.getNotificationAppLaunchDetails();
      final route = from?.notificationResponse?.payload;
      if ((from?.didNotificationLaunchApp ?? false) && route != null) onOpen?.call(route);
    } on Object {
      // Starting on the home screen is fine too.
    }
  }

  /// Plans one alert. It stays silent while the app is open, where the app
  /// itself says it. [tone] names a file in assets/tones. With [weekly] it
  /// comes back every week at the same time on the clock.
  Future<bool> plan(
    String key,
    DateTime when, {
    required String title,
    String body = '',
    required String route,
    String? tone,
    bool weekly = false,
    bool daily = false,
  }) async {
    if (!_ready && !await allow()) return false;
    try {
      final sound = tone == null ? null : await _ownSound(tone);
      await _plugin.zonedSchedule(
        id: _number(key),
        scheduledDate: tz.TZDateTime.from(when, tz.local),
        notificationDetails: NotificationDetails(
          iOS: DarwinNotificationDetails(
            presentAlert: false,
            presentBanner: false,
            presentSound: false,
            sound: sound,
            interruptionLevel: tone == null ? null : InterruptionLevel.timeSensitive,
          ),
          macOS: DarwinNotificationDetails(
            presentAlert: false,
            presentBanner: false,
            presentSound: false,
            sound: sound,
          ),
          android: tone == null
              ? const AndroidNotificationDetails('news', 'News')
              : const AndroidNotificationDetails(
                  'alarms',
                  'Alarms',
                  importance: Importance.max,
                  category: AndroidNotificationCategory.alarm,
                ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: weekly
            ? DateTimeComponents.dayOfWeekAndTime
            : daily
            ? DateTimeComponents.time
            : null,
        title: title,
        body: body,
        payload: route,
      );
      return true;
    } on Object {
      return false;
    }
  }

  Future<void> drop(String key) async {
    try {
      await _plugin.cancel(id: _number(key));
    } on Object {
      // A leftover alert does no harm.
    }
  }

  /// The system plays sounds only from Library/Sounds. Null means its own.
  Future<String?> _ownSound(String tone) => Tones.install(tone);

  // ---------------------------------------------------------------- places

  /// Tells the user once when they reach [lat], [lon], also with the app
  /// closed. The phone watches the circle, the app learns nothing from it.
  Future<bool> watchPlace(String id, String name, double lat, double lon, String route) async {
    if (!await allow()) return false;
    return await native<bool>(_places, 'set', {
          'id': _number('place:$id'),
          'title': name,
          'body': 'You are here. Open Maps to check in',
          'lat': lat,
          'lon': lon,
          'radius': 120.0,
          'route': route,
        }) ??
        false;
  }

  Future<void> leavePlace(String id) => native<bool>(_places, 'clear', {'id': _number('place:$id')});

  // ---------------------------------------------------------------- events

  Future<void> _on(GameEvent e) async {
    if (e.type == Ev.placeVisited) {
      final id = e.str('place'), docs = _ref.read(docsProvider('arrivals').notifier);
      if (_ref.read(docsProvider('arrivals')).containsKey(id)) {
        await docs.remove(id);
        await leavePlace(id);
      }
      return;
    }
    final prefs = _ref.read(prefsProvider);
    if (!prefs.systemAlerts || !prefs.alertsFor('wheels')) return;
    if (!_ready && !await allow()) return;
    switch (e.type) {
      case Ev.deliveryRequested:
        await plan(
          e.id,
          e.at.add(Duration(seconds: e.integer('seconds'))),
          title: '${vehicleById[e.str('vehicle')]?.name} has arrived',
          body: e.str('dest') == 'here'
              ? 'Waiting where you called it'
              : 'Waiting at ${placeById[e.str('dest')]?.name ?? 'your pin'}',
          route: '/app/wheels',
        );
      case Ev.deliveryArrived when !_inFront:
        // Music keeps the app running in the background. The alert is all
        // the user sees there, so it stays until they come back.
        _seen.add(e.str('delivery'));
      case Ev.deliveryArrived || Ev.deliveryCancelled:
        await drop(e.str('delivery'));
      default:
    }
  }
}

/// The alarm tones of this app, made by tools/make_tones.py.
class Tones {
  static const all = {
    'first_light': 'First Light',
    'copper': 'Copper',
    'night_bus': 'Night Bus',
    'harbour': 'Harbour',
    'kettle': 'Kettle',
    'pager': 'Pager',
  };

  static String asset(String tone) => 'assets/tones/$tone.caf';

  /// Copies [tone] to where the system looks for sounds of this app.
  static Future<String?> install(String tone) async {
    if (!Platform.isIOS && !Platform.isMacOS) return null;
    try {
      final f = File('${(await getLibraryDirectory()).path}/Sounds/$tone.caf');
      if (!f.existsSync()) {
        final data = await rootBundle.load(asset(tone));
        f.createSync(recursive: true);
        await f.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      }
      return '$tone.caf';
    } on Object {
      return null;
    }
  }
}
