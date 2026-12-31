import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Collects frame timings while a test is on screen.
class FrameStats extends ChangeNotifier {
  FrameStats() {
    SchedulerBinding.instance.addTimingsCallback(_add);
  }
  final List<FrameTiming> _f = [];

  void _add(List<FrameTiming> t) {
    _f.addAll(t);
    if (_f.length > 1200) _f.removeRange(0, _f.length - 1200);
    notifyListeners();
  }

  void reset() {
    _f.clear();
    notifyListeners();
  }

  int get frames => _f.length;

  double get fps {
    if (_f.length < 2) return 0;
    final us =
        _f.last.timestampInMicroseconds(FramePhase.vsyncStart) -
        _f.first.timestampInMicroseconds(FramePhase.vsyncStart);
    return us <= 0 ? 0 : (_f.length - 1) * 1e6 / us;
  }

  double _pct(Duration Function(FrameTiming) pick, double p) {
    if (_f.isEmpty) return 0;
    final v = _f.map((e) => pick(e).inMicroseconds).toList()..sort();
    return v[((v.length - 1) * p).round()] / 1000;
  }

  double get build99 => _pct((e) => e.buildDuration, .99);
  double get raster50 => _pct((e) => e.rasterDuration, .5);
  double get raster99 => _pct((e) => e.rasterDuration, .99);

  /// Share of frames whose build or raster work missed the 120 Hz budget.
  double get over120 => _f.isEmpty
      ? 0
      : _f
                .where(
                  (e) =>
                      e.buildDuration.inMicroseconds > 8333 ||
                      e.rasterDuration.inMicroseconds > 8333,
                )
                .length /
            _f.length;

  String get line =>
      'fps=${fps.toStringAsFixed(1)} frames=$frames '
      'build99=${build99.toStringAsFixed(2)}ms raster50=${raster50.toStringAsFixed(2)}ms '
      'raster99=${raster99.toStringAsFixed(2)}ms over8.3ms=${(over120 * 100).toStringAsFixed(1)}%';

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_add);
    super.dispose();
  }
}
