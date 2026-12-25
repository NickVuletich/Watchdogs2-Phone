import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'game.dart';

enum MotionLevel {
  full('Full'),
  calm('Calm'),
  off('Off');

  const MotionLevel(this.label);
  final String label;
}

@immutable
class Prefs {
  const Prefs(this._j);
  final Map<String, Object?> _j;

  T _get<T>(String k, T or) => _j[k] is T ? _j[k]! as T : or;

  /// The introduction has been seen.
  bool get intro => _get('intro', false);

  String get name => _get('name', 'Proof');
  String get handle => _get('handle', 'proof');

  /// Which wallpaper scene, or 6 for a photo.
  int get wallpaper => _get('wallpaper', 1);
  String? get wallpaperPhoto => _j['wallpaperPhoto'] as String?;

  /// Index into the ink pairs in the design system.
  int get inks => _get('inks', 0);
  MotionLevel get motion => MotionLevel.values.byName(_get('motion', 'full'));
  bool get haptics => _get('haptics', true);
  bool get clock24 => _get('clock24', false);
  bool get celsius => _get('celsius', false);

  /// Ask the forecast service about your own area instead of the story city.
  bool get localWeather => _get('localWeather', false);
  bool get weather => _get('weather', true);

  /// The name of a sky that is played instead of the forecast.
  String? get sky => _j['sky'] as String?;

  /// System notifications while the app is closed.
  bool get systemAlerts => _get('systemAlerts', false);
  bool get banners => _get('banners', true);
  bool alertsFor(String app) => !_get<List<Object?>>('muted', const []).contains(app);

  /// Music shows the songs of the phone's own library.
  bool get shelf => _get('shelf', false);

  /// An alert every evening about the challenges of the day.
  bool get dailyReminder => _get('dailyReminder', false);
  bool get debug => _get('debug', false);

  /// Maps shows the map file the user added.
  bool get ownMap => _get('ownMap', false);

  /// Maps in dark colours.
  bool get mapNight => _get('mapNight', false);

  /// Position comes from the phone, not the simulation.
  bool get realPosition => _get('realPosition', false);
}

final prefsProvider = NotifierProvider<PrefsNotifier, Prefs>(PrefsNotifier.new);

class PrefsNotifier extends Notifier<Prefs> {
  @override
  Prefs build() => Prefs(ref.watch(docsProvider('prefs'))['main'] ?? const {});

  Future<void> set(String key, Object? value) => ref.read(docsProvider('prefs').notifier).put('main', {
    ...ref.read(docsProvider('prefs'))['main'] ?? const {},
    key: value,
  });

  Future<void> mute(String app, bool on) {
    final muted = {...?(state._j['muted'] as List?)?.cast<String>()};
    on ? muted.add(app) : muted.remove(app);
    return set('muted', muted.toList());
  }
}

/// Short vibrations, when allowed.
extension Buzz on WidgetRef {
  void tick() {
    if (read(prefsProvider).haptics) HapticFeedback.selectionClick();
  }

  void thud() {
    if (read(prefsProvider).haptics) HapticFeedback.mediumImpact();
  }

  /// Something worked, needs care, or did not work.
  void well() {
    if (read(prefsProvider).haptics) HapticFeedback.successNotification();
  }

  void careful() {
    if (read(prefsProvider).haptics) HapticFeedback.warningNotification();
  }

  void wrong() {
    if (read(prefsProvider).haptics) HapticFeedback.errorNotification();
  }

  void slam() {
    if (read(prefsProvider).haptics) HapticFeedback.heavyImpact();
  }
}
