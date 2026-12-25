import 'package:material_ui/material_ui.dart';

import '../core/content/entities.dart';

/// The supplied icons, by app. docs/ASSET_INVENTORY.md has the full list.
/// Every app has one: a part without an icon lives inside another app.
const appIcons = {
  'ops': 'eye',
  'scout': 'pin',
  'guide': 'bulb',
  'atlas': 'map',
  'research': 'key',
  'wheels': 'ring',
  'driver': 'arrow',
  'depot': 'phone',
  'deck': 'notes',
  'cam': 'camera',
  'crew': 'cards',
  'settings': 'gears',
  'roll': 'gallery',
  // Drawn for this project, tools/make_new_icons.py.
  'clock': 'clock',
  'tasks': 'tasks',
  'film': 'film',
  'rivals': 'rivals',
  'ghosts': 'ghosts',
  'dash': 'dash',
};

const background = AssetImage('assets/backgrounds/home.png');

AssetImage iconOf(String app) => AssetImage('assets/icons/${appIcons[app]}.png');

/// The supplied background, uncropped in height wherever the space allows.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, this.align = Alignment.topCenter});
  final Alignment align;
  @override
  Widget build(BuildContext context) => Image(
    image: background,
    fit: BoxFit.cover,
    alignment: align,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
    gaplessPlayback: true,
  );
}

/// Loads the supplied pictures before the first screen, so nothing pops in.
Future<void> loadPictures(BuildContext context) => Future.wait([
  for (final p in [background, for (final id in appIcons.keys) iconOf(id)]) precacheImage(p, context),
]);

/// An app's icon. The art keeps its own outline and proportions inside [size].
class AppIcon extends StatelessWidget {
  const AppIcon(this.id, {super.key, this.size = 56, this.dim = false});
  final String id;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: dim ? .4 : 1,
    child: Image(
      image: iconOf(id),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      gaplessPlayback: true,
    ),
  );
}

/// What kind of machine a target is.
IconData entityIcon(Entity e) => switch (e.kind) {
  EntityKind.person => Icons.person_sharp,
  _ => switch (e.id) {
    final s when s.contains('kiosk') => Icons.local_parking_sharp,
    final s when s.contains('billboard') => Icons.tv_sharp,
    final s when s.contains('signal') => Icons.traffic_sharp,
    final s when s.contains('relay') => Icons.cell_tower_sharp,
    final s when s.contains('halo') => Icons.track_changes_sharp,
    final s when s.contains('vend') => Icons.local_drink_sharp,
    final s when s.contains('cam') => Icons.videocam_sharp,
    final s when s.contains('lift') => Icons.elevator_sharp,
    final s when s.contains('gate') => Icons.door_sliding_sharp,
    _ => Icons.memory_sharp,
  },
};
