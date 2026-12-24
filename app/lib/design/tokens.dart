import 'package:flutter/painting.dart';

/// Colours taken from the supplied icons and background. Accents are for use
/// on [ink], never on [paper].
abstract final class Hue {
  static const ink = Color(0xFF0B0B0D);
  static const ink2 = Color(0xFF161719);
  static const ink3 = Color(0xFF242529);
  static const line = Color(0xFF3B3D43);
  static const paper = Color(0xFFF5F5F2);
  static const paper2 = Color(0xFFD9DADB);
  static const mute = Color(0xFFA3A5AA);

  /// Pink of the music icon, a little lighter so it reads on black.
  static const flare = Color(0xFFF0468C);

  /// Teal of the background.
  static const tide = Color(0xFF35C2BC);

  /// Blue of the gears and the map arrow.
  static const dusk = Color(0xFF4C9CF2);

  /// Yellow of the bulb.
  static const brass = Color(0xFFFFDB12);

  /// Green of the small gear.
  static const leaf = Color(0xFF3CCB8B);

  /// Orange of the contact cards.
  static const amber = Color(0xFFF99F1B);
  static const alert = Color(0xFFFF5A4F);

  /// Behind white numbers.
  static const badge = Color(0xFFD5303A);
}

abstract final class Type {
  static const _title = [FontVariation('wdth', 100), FontVariation('wght', 720)];

  // Without a colour, text takes the one of the app it stands in.

  /// Titles and large numbers.
  static TextStyle display(double size, [Color? c]) => TextStyle(
    fontFamily: 'Archivo',
    fontVariations: _title,
    fontSize: size,
    height: 1.08,
    letterSpacing: -size * .01,
    color: c,
  );

  static TextStyle body([double size = 15, Color? c, double w = 440]) => TextStyle(
    fontFamily: 'Archivo',
    fontVariations: [const FontVariation('wdth', 100), FontVariation('wght', w)],
    fontSize: size,
    height: 1.35,
    color: c,
  );

  static TextStyle strong([double size = 15, Color? c]) => body(size, c, 680);

  /// Pixel type. System state only: counts, times, coordinates, logs.
  static TextStyle state([double size = 11, Color? c]) =>
      TextStyle(fontFamily: 'DepartureMono', fontSize: size, height: 1.3, color: c);
}

abstract final class Gap {
  static const s = 8.0, m = 12.0, l = 16.0, xl = 24.0;
  static const page = EdgeInsets.fromLTRB(16, 12, 16, 32);
}
