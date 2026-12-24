import 'dart:math';
import 'dart:typed_data';

/// Recognises a recording by the pattern of its loudest tones over time.
///
/// The sound becomes a picture of pitch over time. Only the peaks are kept,
/// because they survive noise and small speakers. Pairs of peaks form keys,
/// and a true match has many keys at the same distance in time.
const rate = 11025, _n = 1024, _hop = 512;

/// 16-bit sound at 44.1 kHz to numbers at [rate].
Float64List prepare(Int16List pcm, {int channels = 1}) {
  final step = 4 * channels, out = Float64List(pcm.length ~/ step);
  for (var i = 0; i < out.length; i++) {
    var s = 0;
    for (var k = 0; k < step; k++) {
      s += pcm[i * step + k];
    }
    out[i] = s / step / 32768;
  }
  return out;
}

typedef Peak = ({int t, int f});

List<Peak> peaksOf(Float64List x) {
  final frames = (x.length - _n) ~/ _hop + 1;
  if (frames < 8) return const [];
  final window = [for (var i = 0; i < _n; i++) .5 - .5 * cos(2 * pi * i / _n)];
  const top = 420;
  final mags = <Float64List>[];
  final re = Float64List(_n), im = Float64List(_n);
  for (var t = 0; t < frames; t++) {
    for (var i = 0; i < _n; i++) {
      re[i] = x[t * _hop + i] * window[i];
      im[i] = 0;
    }
    _fft(re, im);
    final m = Float64List(top);
    for (var f = 0; f < top; f++) {
      m[f] = log(1e-6 + re[f] * re[f] + im[f] * im[f]);
    }
    mags.add(m);
  }
  const bands = [8, 24, 48, 90, 160, 270, 419];
  final out = <Peak>[];
  for (var t = 0; t < frames; t++) {
    final m = mags[t];
    for (var b = 0; b + 1 < bands.length; b++) {
      var best = bands[b];
      for (var f = bands[b]; f < bands[b + 1]; f++) {
        if (m[f] > m[best]) best = f;
      }
      // Keep it only if nothing nearby in time is louder at that pitch.
      var keep = m[best] > -7;
      for (var dt = -5; dt <= 5 && keep; dt++) {
        final o = t + dt;
        if (dt == 0 || o < 0 || o >= frames) continue;
        for (var df = -3; df <= 3; df++) {
          final f = best + df;
          if (f >= 0 && f < top && mags[o][f] > m[best]) {
            keep = false;
            break;
          }
        }
      }
      if (keep) out.add((t: t, f: best));
    }
  }
  return out;
}

/// Key and time of every pair of peaks.
Iterable<(int, int)> keysOf(List<Peak> p, {int fan = 5}) sync* {
  for (var i = 0; i < p.length; i++) {
    var made = 0;
    for (var j = i + 1; j < p.length && made < fan; j++) {
      final dt = p[j].t - p[i].t;
      if (dt < 2) continue;
      if (dt > 63) break;
      made++;
      yield (p[i].f << 15 | p[j].f << 6 | dt, p[i].t);
    }
  }
}

class Library {
  Library(this.songs, this._index);

  /// 'EAR1', song count, names, then key (uint32), song (uint8), time (uint16).
  factory Library.read(ByteData d) {
    if (d.getUint32(0) != 0x45415231) throw const FormatException('not a fingerprint file');
    var o = 5;
    final songs = <String>[];
    for (var i = d.getUint8(4); i > 0; i--) {
      final n = d.getUint8(o);
      songs.add(String.fromCharCodes([for (var k = 1; k <= n; k++) d.getUint8(o + k)]));
      o += n + 1;
    }
    final index = <int, List<int>>{};
    for (; o + 7 <= d.lengthInBytes; o += 7) {
      (index[d.getUint32(o)] ??= []).add(d.getUint8(o + 4) << 16 | d.getUint16(o + 5));
    }
    return Library(songs, index);
  }

  final List<String> songs;
  final Map<int, List<int>> _index;

  /// The best match, or null when nothing stands out. [score] is how many
  /// pairs agree on the same moment in the song.
  ({String song, int score, double at})? match(Float64List x) {
    final votes = <int, int>{};
    for (final (key, t) in keysOf(peaksOf(x))) {
      for (final v in _index[key] ?? const <int>[]) {
        final song = v >> 16, slot = (v & 0xffff) - t + 256;
        if (slot < 0) continue;
        final k = song << 16 | slot;
        votes[k] = (votes[k] ?? 0) + 1;
      }
    }
    final best = <int, (int, int)>{};
    votes.forEach((k, n) {
      // Neighbouring slots belong together: a recording rarely starts on a frame.
      final near = n + (votes[k + 1] ?? 0);
      if (near > (best[k >> 16]?.$1 ?? 0)) best[k >> 16] = (near, (k & 0xffff) - 256);
    });
    if (best.isEmpty) return null;
    final order = best.entries.toList()..sort((a, b) => b.value.$1.compareTo(a.value.$1));
    final (score, slot) = order.first.value;
    final next = order.length > 1 ? order[1].value.$1 : 0;
    if (score < 14 || score < next * 1.8) return null;
    return (song: songs[order.first.key], score: score, at: slot * _hop / rate);
  }
}

void _fft(Float64List re, Float64List im) {
  final n = re.length;
  for (var i = 1, j = 0; i < n; i++) {
    var bit = n >> 1;
    for (; j & bit != 0; bit >>= 1) {
      j ^= bit;
    }
    j ^= bit;
    if (i < j) {
      final a = re[i];
      re[i] = re[j];
      re[j] = a;
    }
  }
  for (var len = 2; len <= n; len <<= 1) {
    final half = len >> 1, step = -2 * pi / len;
    for (var k = 0; k < half; k++) {
      final wr = cos(step * k), wi = sin(step * k);
      for (var i = k; i < n; i += len) {
        final j = i + half;
        final xr = re[j] * wr - im[j] * wi, xi = re[j] * wi + im[j] * wr;
        re[j] = re[i] - xr;
        im[j] = im[i] - xi;
        re[i] += xr;
        im[i] += xi;
      }
    }
  }
}
