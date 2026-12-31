import 'dart:async';
import 'dart:math' as math;

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart' as ja;

import 'alerts.dart';
import 'game.dart';
import 'prefs.dart';
import 'native.dart';

/// Alarms and timers are named the way the system wants it.
String newUuid() {
  final r = math.Random.secure(), b = [for (var i = 0; i < 16; i++) r.nextInt(256)];
  b[6] = b[6] & 0x0f | 0x40;
  b[8] = b[8] & 0x3f | 0x80;
  final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

@immutable
class Alarm {
  const Alarm({
    required this.id,
    required this.hour,
    required this.minute,
    this.days = const {},
    this.label = '',
    this.tone = 'first_light',
    this.on = true,
    this.once,
  });

  factory Alarm.of(String id, Map<String, Object?> j) => Alarm(
    id: id,
    hour: (j['hour'] as num? ?? 7).toInt(),
    minute: (j['minute'] as num? ?? 0).toInt(),
    days: {for (final d in j['days'] as List? ?? const []) (d as num).toInt()},
    label: j['label'] as String? ?? '',
    tone: Tones.all.containsKey(j['tone']) ? j['tone']! as String : 'first_light',
    on: j['on'] == true,
    once: j['once'] == null ? null : DateTime.fromMillisecondsSinceEpoch((j['once']! as num).toInt()),
  );

  final String id, label, tone;
  final int hour, minute;

  /// Monday is 1. Empty means it rings one time, at [once].
  final Set<int> days;
  final bool on;
  final DateTime? once;

  Map<String, Object?> toJson() => {
    'hour': hour,
    'minute': minute,
    'days': days.toList()..sort(),
    'label': label,
    'tone': tone,
    'on': on,
    'once': ?once?.millisecondsSinceEpoch,
  };

  Alarm copy({
    int? hour,
    int? minute,
    Set<int>? days,
    String? label,
    String? tone,
    bool? on,
    DateTime? once,
  }) => Alarm(
    id: id,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    days: days ?? this.days,
    label: label ?? this.label,
    tone: tone ?? this.tone,
    on: on ?? this.on,
    once: once ?? this.once,
  );

  /// The next time on the clock after [now], on one of [days] if there are any.
  DateTime after(DateTime now) {
    for (var i = 0; i < 9; i++) {
      final t = DateTime(now.year, now.month, now.day + i, hour, minute);
      if (t.isAfter(now) && (days.isEmpty || days.contains(t.weekday))) return t;
    }
    return DateTime(now.year, now.month, now.day + 1, hour, minute);
  }

  /// When it rings next, or null.
  DateTime? next(DateTime now) => !on
      ? null
      : days.isEmpty
      ? once
      : after(now);
}

@immutable
class Countdown {
  const Countdown(this.id, this.label, this.total, this.tone, {this.ends, this.left = Duration.zero});

  factory Countdown.of(String id, Map<String, Object?> j) => Countdown(
    id,
    j['label'] as String? ?? '',
    Duration(seconds: (j['total'] as num? ?? 60).toInt()),
    j['tone'] as String? ?? 'pager',
    ends: j['ends'] == null ? null : DateTime.fromMillisecondsSinceEpoch((j['ends']! as num).toInt()),
    left: Duration(milliseconds: (j['left'] as num? ?? 0).toInt()),
  );

  final String id, label, tone;
  final Duration total;

  /// Null while it is paused, with [left] still to go.
  final DateTime? ends;
  final Duration left;

  Duration remaining(DateTime now) {
    final d = ends?.difference(now) ?? left;
    return d.isNegative ? Duration.zero : d;
  }

  Map<String, Object?> toJson() => {
    'label': label,
    'total': total.inSeconds,
    'tone': tone,
    'ends': ?ends?.millisecondsSinceEpoch,
    'left': left.inMilliseconds,
  };
}

/// Something that is ringing right now.
typedef Ring = ({String id, String title, String tone, bool alarm});

/// Who wakes the user when the app is closed.
enum Waker {
  /// The alarm service of iOS 26 and later, also in silent mode.
  system,

  /// A notification, which stays quiet in silent mode.
  alert,

  /// Nothing. The app rings only while it is open.
  none,
}

final alarmsProvider = Provider<List<Alarm>>((ref) {
  final all = [for (final e in ref.watch(docsProvider('alarms')).entries) Alarm.of(e.key, e.value)];
  return all..sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
});

final timersProvider = Provider<List<Countdown>>(
  (ref) => [for (final e in ref.watch(docsProvider('timers')).entries) Countdown.of(e.key, e.value)],
);

/// Holds what is ringing. Alarms and timers are changed through it, so the
/// system always knows the same as the app.
final clockworkProvider = NotifierProvider<Clockwork, Ring?>(Clockwork.new);

class Clockwork extends Notifier<Ring?> {
  DateTime? _seen;
  Waker? _waker;

  @override
  Ring? build() => null;

  DateTime get _now => ref.read(clockProvider)();
  Docs get _alarms => ref.read(docsProvider('alarms').notifier);
  Docs get _timers => ref.read(docsProvider('timers').notifier);

  /// Asks the user once. Called when they set the first alarm or timer.
  Future<Waker> waker() async {
    if (_waker case final w?) return w;
    final answer = await native<String>(alarmChannel, 'ask');
    if (answer == 'yes') return _waker = Waker.system;
    final ok = await ref.read(alertsProvider).allow();
    if (!ref.mounted) return Waker.none;
    return _waker = ok ? Waker.alert : Waker.none;
  }

  // ---------------------------------------------------------------- alarms

  /// Saves [a] and plans it. Returns how it will wake the user.
  Future<Waker> save(Alarm a) async {
    final full = a.on && a.days.isEmpty ? a.copy(once: a.after(_now)) : a;
    await _alarms.put(a.id, full.toJson());
    if (!full.on) {
      await _forget(a.id);
      return _waker ?? Waker.none;
    }
    final how = await waker();
    await _plan(full, how);
    return how;
  }

  Future<void> remove(String id) async {
    await _forget(id);
    await _alarms.remove(id);
  }

  Future<void> _plan(Alarm a, Waker how) async {
    await _forget(a.id);
    final title = a.label.isEmpty ? 'Alarm' : a.label;
    if (how == Waker.system) {
      await native<bool>(alarmChannel, 'set', {
        'id': a.id,
        if (a.days.isEmpty) 'at': a.once!.millisecondsSinceEpoch / 1000,
        'hour': a.hour,
        'minute': a.minute,
        'days': a.days.toList(),
        'title': title,
        'sound': ?await Tones.install(a.tone),
      });
    } else if (how == Waker.alert) {
      final alerts = ref.read(alertsProvider);
      for (final d in a.days.isEmpty ? {0} : a.days) {
        await alerts.plan(
          '${a.id}:$d',
          a.days.isEmpty ? a.once! : a.copy(days: {d}).after(_now),
          title: title,
          body: 'Open Clock to stop it',
          route: '/app/clock',
          tone: a.tone,
          weekly: a.days.isNotEmpty,
        );
      }
    }
  }

  Future<void> _forget(String id) async {
    await native<bool>(alarmChannel, 'cancel', {'id': id});
    final alerts = ref.read(alertsProvider);
    for (var d = 0; d < 8; d++) {
      await alerts.drop('$id:$d');
    }
  }

  // ---------------------------------------------------------------- timers

  Future<Waker> start(Duration total, {String label = '', String tone = 'pager'}) async {
    final t = Countdown(newUuid(), label, total, tone, ends: _now.add(total));
    await _timers.put(t.id, t.toJson());
    final how = await waker();
    await _planTimer(t, how);
    return how;
  }

  Future<void> pause(Countdown t) async {
    await _timers.put(t.id, Countdown(t.id, t.label, t.total, t.tone, left: t.remaining(_now)).toJson());
    await _forget(t.id);
  }

  Future<void> goOn(Countdown t, {Duration more = Duration.zero}) async {
    final left = t.remaining(_now) + more, run = t.ends != null || more == Duration.zero;
    final next = Countdown(
      t.id,
      t.label,
      left > t.total ? left : t.total,
      t.tone,
      ends: run ? _now.add(left) : null,
      left: left,
    );
    await _timers.put(t.id, next.toJson());
    if (run) await _planTimer(next, await waker());
  }

  Future<void> cancel(String id) async {
    await _forget(id);
    await _timers.remove(id);
  }

  Future<void> _planTimer(Countdown t, Waker how) async {
    await _forget(t.id);
    final title = t.label.isEmpty ? 'Timer finished' : t.label;
    if (how == Waker.system) {
      await native<bool>(alarmChannel, 'set', {
        'id': t.id,
        'at': t.ends!.millisecondsSinceEpoch / 1000,
        'title': title,
        'sound': ?await Tones.install(t.tone),
      });
    } else if (how == Waker.alert) {
      await ref
          .read(alertsProvider)
          .plan('${t.id}:0', t.ends!, title: title, route: '/app/clock', tone: t.tone);
    }
  }

  /// Clock and Challenges are set aside: nothing they planned may still go off.
  Future<void> standDown() async {
    for (final a in ref.read(alarmsProvider).where((a) => a.on)) {
      await _forget(a.id);
      await _alarms.put(a.id, a.copy(on: false).toJson());
    }
    for (final t in ref.read(timersProvider)) {
      await cancel(t.id);
    }
    if (ref.read(prefsProvider).dailyReminder) {
      await ref.read(alertsProvider).drop('dailies');
      await ref.read(prefsProvider.notifier).set('dailyReminder', false);
    }
  }

  // --------------------------------------------------------------- ringing

  /// Looks what is due. The shell calls it every second.
  Future<void> check() async {
    final now = _now, from = _seen ?? now;
    _seen = now;
    Ring? due;
    bool passed(DateTime t) =>
        !t.isAfter(now) && t.isAfter(from) && now.difference(t) < const Duration(minutes: 1);
    for (final a in ref.read(alarmsProvider)) {
      if (!a.on) continue;
      // A minute earlier, so that the one due now is not skipped.
      final t = a.days.isEmpty ? a.once : a.after(now.subtract(const Duration(minutes: 1)));
      if (t == null || t.isAfter(now)) continue;
      if (a.days.isEmpty) unawaited(_alarms.put(a.id, a.copy(on: false).toJson()));
      if (passed(t)) {
        due = (id: a.id, title: a.label.isEmpty ? 'Alarm' : a.label, tone: a.tone, alarm: true);
      }
    }
    for (final t in ref.read(timersProvider)) {
      final end = t.ends;
      if (end == null || end.isAfter(now)) continue;
      unawaited(_timers.remove(t.id));
      if (passed(end)) {
        due = (id: t.id, title: t.label.isEmpty ? 'Timer finished' : t.label, tone: t.tone, alarm: false);
      }
    }
    // The system shows and plays its own alarm, also over this app.
    if (due == null || await waker() == Waker.system || !ref.mounted) return;
    state = due;
    await ref.read(bellProvider).ring(due.tone);
  }

  Future<void> stop({Duration? again}) async {
    final r = state;
    state = null;
    await ref.read(bellProvider).stop();
    if (r != null && again != null) await start(again, label: r.title, tone: r.tone);
  }
}

/// Plays one tone in a loop. Tests put a silent one in its place.
abstract class Bell {
  Future<void> ring(String tone);
  Future<void> stop();
}

final bellProvider = Provider<Bell>((ref) {
  final b = PhoneBell();
  ref.onDispose(b.stop);
  return b;
});

class PhoneBell implements Bell {
  ja.AudioPlayer? _p;

  @override
  Future<void> ring(String tone) async {
    try {
      final p = _p ??= ja.AudioPlayer();
      await (await AudioSession.instance).configure(const AudioSessionConfiguration.music());
      await p.setAsset(Tones.asset(tone));
      await p.setLoopMode(ja.LoopMode.one);
      unawaited(p.play());
    } on Object {
      // The page on the screen still tells.
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _p?.stop();
    } on Object {
      // Nothing was playing.
    }
  }
}
