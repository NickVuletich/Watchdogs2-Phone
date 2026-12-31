import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/vehicles.dart';
import 'package:halftone/core/model/events.dart';

import 'phone.dart';

/// Stands in for the part of iOS that shows alerts.
class _Alerts {
  _Alerts(WidgetTester t, {this.startedFrom}) {
    FlutterLocalNotificationsPlatform.instance = IOSFlutterLocalNotificationsPlugin();
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (c) async {
        calls.add(c.method);
        switch (c.method) {
          case 'zonedSchedule':
            waiting.add((c.arguments as Map)['title'] as String);
          case 'cancel':
            waiting.clear();
          case 'getNotificationAppLaunchDetails':
            return {
              'notificationLaunchedApp': startedFrom != null,
              if (startedFrom != null)
                'notificationResponse': {
                  'notificationId': 1,
                  'notificationResponseType': 0,
                  'payload': startedFrom,
                },
            };
        }
        return true;
      },
    );
  }
  final String? startedFrom;
  final calls = <String>[], waiting = <String>[];
}

const _on = {
  'prefs': {
    'main': <String, Object?>{'motion': 'calm', 'intro': true, 'systemAlerts': true},
  },
};

Future<void> _send(Phone p) async {
  await p.game.perform(
    Draft(Ev.deliveryRequested, {
      'vehicle': vehicles.first.id,
      'from': 'depot',
      'dest': 'here',
      'lat': 37.77,
      'lon': -122.42,
      'seconds': 60,
      'spend': 0,
    }),
  );
  await p.settle();
}

void main() {
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  testWidgets('an alert goes away when the user sees the delivery arrive', (t) async {
    final a = _Alerts(t);
    final p = await Phone.start(t, docs: _on, at: DateTime.now());
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _send(p);
    expect(a.waiting, ['${vehicles.first.name} has arrived']);
    await p.wait(const Duration(seconds: 61));
    expect(p.world.activeDelivery, isNull);
    expect(a.waiting, isEmpty);
  }, variant: ios);

  testWidgets('an alert stays while the app plays music in the background', (t) async {
    final a = _Alerts(t);
    final p = await Phone.start(t, docs: _on, at: DateTime.now());
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _send(p);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await p.wait(const Duration(seconds: 61));
    expect(p.world.activeDelivery, isNull);
    expect(a.waiting, hasLength(1));
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await p.settle();
    expect(a.waiting, isEmpty);
  }, variant: ios);

  testWidgets('an alert that starts the app opens its page', (t) async {
    _Alerts(t, startedFrom: '/app/ops');
    final p = await Phone.start(t, docs: _on);
    expect(p.router.state.uri.path, '/app/ops');
  }, variant: ios);

  testWidgets('nothing asks for permission while alerts are off', (t) async {
    final a = _Alerts(t, startedFrom: '/app/wheels');
    await Phone.start(t);
    expect(a.calls, isEmpty);
  }, variant: ios);

  test('the iOS app asks to hear about tapped alerts', () {
    expect(
      File('ios/Runner/AppDelegate.swift').readAsStringSync(),
      contains('UNUserNotificationCenter.current().delegate = self'),
    );
  });
}
