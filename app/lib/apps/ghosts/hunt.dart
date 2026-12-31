import 'dart:math' as math;

/// The creatures. None of them knows it is only a drawing.
enum Kind {
  drifter('Drifter', 'Floats towards you and forgets why.', 1, 1.9, 1, 15),
  darter('Darter', 'Never where it was. Wait until it stops.', 1, 2.6, .8, 30),
  shell('Shell', 'Three layers. Catch it three times.', 3, 1.5, 1.25, 45),
  howler('Howler', 'Comes alone, every fifth wave, and takes its time.', 14, .95, 2.4, 250);

  const Kind(this.label, this.about, this.life, this.speed, this.size, this.points);
  final String label, about;
  final int life, points;

  /// Metres a second towards the player, and metres across.
  final double speed, size;
}

/// The smallest turn from [a] to [b]. Right is positive.
double turnBetween(double a, double b) {
  var d = (b - a) % (2 * math.pi);
  if (d > math.pi) d -= 2 * math.pi;
  return d;
}

class Phantom {
  Phantom(this.kind, this.yaw, this.pitch, this.far, this.seed) : life = kind.life;
  final Kind kind;
  final int seed;

  /// Direction from the player, in radians, and distance in metres.
  double yaw, pitch, far;
  double age = 0;
  int life;

  /// Seconds since it was hit, or caught.
  double hit = 9, gone = -1;
  bool get caught => gone >= 0;

  double _goal = 0, _wait = 1;
}

/// What just happened, for sound of the hand and words on the screen.
enum News { caught, struck, miss, bitten, wave }

/// The rules, without a screen. The world is a ball round the player.
class Hunt {
  Hunt(int seed) : _r = math.Random(seed);
  final math.Random _r;

  /// Where the player looks. Yaw grows to the right, pitch upwards.
  double yaw = 0, pitch = 0;

  final phantoms = <Phantom>[];
  final caught = <Kind, int>{};
  int hearts = 3, score = 0, wave = 0, chain = 0, shots = 0, hits = 0;
  double time = 0, charge = 1, hurt = 9;
  double _rest = 0;
  final _waiting = <Kind>[];
  double _gap = 0;

  bool get over => hearts <= 0;
  int get total => caught.values.fold(0, (a, b) => a + b);

  /// Seconds until the next wave, while there is a break.
  double get rest => _rest;

  void _next() {
    wave++;
    _waiting.clear();
    if (wave % 5 == 0) {
      _waiting.add(Kind.howler);
      for (var i = 0; i < wave ~/ 5 * 2; i++) {
        _waiting.add(Kind.drifter);
      }
      return;
    }
    for (var i = 0; i < 2 + wave * 2 - wave ~/ 6; i++) {
      final k = _r.nextInt(10);
      _waiting.add(
        wave >= 3 && k < 2
            ? Kind.shell
            : wave >= 2 && k < 5
            ? Kind.darter
            : Kind.drifter,
      );
    }
  }

  List<News> step(double dt) {
    if (over) return const [];
    final news = <News>[];
    time += dt;
    hurt += dt;
    charge = math.min(1, charge + dt * .55);
    if (phantoms.isEmpty && _waiting.isEmpty) {
      if (_rest <= 0) _rest = wave == 0 ? .01 : 2.6;
      _rest -= dt;
      if (_rest <= 0) {
        _next();
        news.add(News.wave);
      }
    }
    _gap -= dt;
    final most = 3 + wave ~/ 2;
    if (_waiting.isNotEmpty && _gap <= 0 && phantoms.where((p) => !p.caught).length < most) {
      _gap = math.max(.5, 1.7 - wave * .1);
      // The first ones start in front of the player, later ones anywhere.
      final wide = math.min(math.pi, .5 + wave * .55);
      phantoms.add(
        Phantom(
          _waiting.removeLast(),
          yaw + (_r.nextDouble() * 2 - 1) * wide,
          _r.nextDouble() * .5 - .12,
          17 + _r.nextDouble() * 5,
          _r.nextInt(1 << 20),
        ).._goal = 0,
      );
    }
    for (final p in phantoms) {
      p.age += dt;
      p.hit += dt;
      if (p.caught) {
        p.gone += dt;
        continue;
      }
      final pace = p.kind.speed * (1 + math.min(.8, wave * .06));
      p.far -= pace * dt * (p.hit < .4 ? -1.2 : 1);
      switch (p.kind) {
        case Kind.darter:
          p._wait -= dt;
          if (p._wait <= 0) {
            p._goal = p.yaw + (_r.nextBool() ? 1 : -1) * (.35 + _r.nextDouble() * .4);
            p._wait = 1.1 + _r.nextDouble() * .7;
          }
          if (p._wait > .7) p.yaw += turnBetween(p.yaw, p._goal) * math.min(1, dt * 6);
        case Kind.drifter:
          p.yaw += math.sin(p.age * 1.3 + p.seed) * .16 * dt;
        case Kind.shell:
          p.yaw += math.cos(p.age * .8 + p.seed) * .1 * dt;
        case Kind.howler:
          p.yaw += math.sin(p.age * .5) * .3 * dt;
      }
      p.pitch += math.sin(p.age * 2 + p.seed) * .05 * dt;
      if (p.far < 1.6) {
        p.gone = 9;
        hearts--;
        chain = 0;
        hurt = 0;
        news.add(News.bitten);
      }
    }
    phantoms.removeWhere((p) => p.gone > .7);
    return news;
  }

  /// Throws the net at a direction. Null while it is not ready.
  News? fire(double atYaw, double atPitch) {
    if (over || charge < .17) return null;
    charge -= .17;
    shots++;
    Phantom? best;
    for (final p in phantoms) {
      if (p.caught) continue;
      final dx = turnBetween(atYaw, p.yaw) * math.cos(p.pitch), dy = p.pitch - atPitch;
      // Half of what it covers, and a little more for the hand.
      final reach = p.kind.size * .55 / p.far + .055;
      if (dx * dx + dy * dy < reach * reach && (best == null || p.far < best.far)) best = p;
    }
    if (best == null) {
      chain = 0;
      return News.miss;
    }
    hits++;
    best.hit = 0;
    if (--best.life > 0) return News.struck;
    best.gone = 0;
    chain++;
    caught[best.kind] = (caught[best.kind] ?? 0) + 1;
    // Far away and in a row pays more.
    score += (best.kind.points * (1 + math.min(1.5, (chain - 1) * .15)) * (1 + best.far / 40)).round();
    return News.caught;
  }
}
