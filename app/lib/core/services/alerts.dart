import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../content/places.dart';
import '../content/vehicles.dart';
import '../model/events.dart';
import 'game.dart';
import 'prefs.dart';

final alertsProvider = Provider<Alerts>(Alerts.new);

/// System notifications for things that finish while the app is closed.
class Alerts {
  Alerts(this._ref);
  final Ref _ref;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  final _seen = <String>[];

  bool get _inFront => SchedulerBinding.instance.lifecycleState == AppLifecycleState.resumed;
  int _number(String delivery) => delivery.hashCode & 0x7fffffff;

  /// Removes alerts about things the user can now see in the app.
  Future<void> tidy() async {
    final done = [..._seen];
    _seen.clear();
    try {
      for (final id in done) {
        await _plugin.cancel(id: _number(id));
      }
    } on Object {
      // A leftover alert does no harm.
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
      tz.initializeTimeZones();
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

  Future<void> _on(GameEvent e) async {
    final prefs = _ref.read(prefsProvider);
    if (!prefs.systemAlerts || !prefs.alertsFor('wheels')) return;
    if (!_ready && !await allow()) return;
    try {
      switch (e.type) {
        case Ev.deliveryRequested:
          final due = e.at.add(Duration(seconds: e.integer('seconds')));
          await _plugin.zonedSchedule(
            id: _number(e.id),
            scheduledDate: tz.TZDateTime.from(due, tz.UTC),
            notificationDetails: const NotificationDetails(
              iOS: DarwinNotificationDetails(presentAlert: false, presentBanner: false, presentSound: false),
              macOS: DarwinNotificationDetails(
                presentAlert: false,
                presentBanner: false,
                presentSound: false,
              ),
              android: AndroidNotificationDetails('deliveries', 'Deliveries'),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            title: '${vehicleById[e.str('vehicle')]?.name} has arrived',
            body: e.str('dest') == 'here'
                ? 'Waiting where you called it'
                : 'Waiting at ${placeById[e.str('dest')]?.name ?? 'your pin'}',
            payload: '/app/wheels',
          );
        case Ev.deliveryArrived when !_inFront:
          // Music keeps the app running in the background. The alert is all
          // the user sees there, so it stays until they come back.
          _seen.add(e.str('delivery'));
        case Ev.deliveryArrived || Ev.deliveryCancelled:
          await _plugin.cancel(id: _number(e.str('delivery')));
        default:
      }
    } on Object {
      // An alert that cannot be scheduled must never stop a delivery.
    }
  }
}
