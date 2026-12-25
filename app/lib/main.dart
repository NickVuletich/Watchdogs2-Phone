import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'core/data/db.dart';
import 'core/services/files.dart';
import 'core/services/game.dart';
import 'design/art.dart';
import 'shell/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The app draws its own status rail. iOS keeps its home bar.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [SystemUiOverlay.bottom]);
  if (Platform.isIOS || Platform.isAndroid) {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }
  runApp(await boot(Directory(p.join((await getApplicationSupportDirectory()).path, 'phone'))));
}

/// Opens everything stored under [root] and returns the app, ready to run.
Future<Widget> boot(Directory root) async {
  // Enough for a car from every side. The rest is read again when needed.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 48 << 20;
  try {
    await root.create(recursive: true);
    final store = Store.file(File(p.join(root.path, 'phone.sqlite')));
    final (saved, _) = await (Boot.load(store), Shaders.load()).wait;
    return ProviderScope(
      overrides: [
        storeProvider.overrideWithValue(store),
        bootProvider.overrideWithValue(saved),
        filesProvider.overrideWithValue(Files(root)),
      ],
      child: const PhoneApp(),
    );
  } on Object catch (e) {
    return BootProblem('$e');
  }
}
