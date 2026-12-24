import 'package:flutter/painting.dart';

/// Colours of the print shop. Accents are for use on [ink], never on [paper].
abstract final class Hue {
  static const ink = Color(0xFF0C0D10);
  static const ink2 = Color(0xFF15171C);
  static const ink3 = Color(0xFF20232A);
  static const line = Color(0xFF343842);
  static const paper = Color(0xFFF1EFE8);
  static const paper2 = Color(0xFFDAD6CA);
  static const mute = Color(0xFF9A9CA5);
  static const flare = Color(0xFFFF6A3D);
  static const tide = Color(0xFF3FD9C4);
  static const dusk = Color(0xFF9B83FF);
  static const brass = Color(0xFFE8C547);
  static const alert = Color(0xFFFF4D5E);
  static const leaf = Color(0xFF8FD16A);
  static const rose = Color(0xFFFF8FB1);
}

abstract final class Type {
  static const _wide = [FontVariation('wdth', 112), FontVariation('wght', 820)];

  /// Large, wide and heavy. Titles only.
  static TextStyle display(double size, [Color c = Hue.paper]) => TextStyle(
    fontFamily: 'Archivo',
    fontVariations: _wide,
    fontSize: size,
    height: 1.02,
    letterSpacing: -size * .012,
    color: c,
  );

  static TextStyle body([double size = 15, Color c = Hue.paper, double w = 440]) => TextStyle(
    fontFamily: 'Archivo',
    fontVariations: [const FontVariation('wdth', 100), FontVariation('wght', w)],
    fontSize: size,
    height: 1.35,
    color: c,
  );

  static TextStyle strong([double size = 15, Color c = Hue.paper]) => body(size, c, 680);

  /// Pixel type. System state only: counts, times, coordinates, logs.
  static TextStyle state([double size = 11, Color c = Hue.paper]) =>
      TextStyle(fontFamily: 'DepartureMono', fontSize: size, height: 1.3, color: c);
}

abstract final class Gap {
  static const s = 8.0, m = 12.0, l = 16.0, xl = 24.0;
  static const page = EdgeInsets.fromLTRB(16, 12, 16, 32);
}
