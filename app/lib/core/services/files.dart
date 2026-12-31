import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// Folders the app writes to. Paths are rebuilt at launch, because iOS moves
/// the container when an app is reinstalled. Only file names are saved.
class Files {
  Files(this.root);
  final Directory root;

  Directory _dir(String name) => Directory(p.join(root.path, name))..createSync(recursive: true);
  Directory get photos => _dir('photos');
  Directory get music => _dir('music');
  Directory get packs => _dir('packs');
  Directory get films => _dir('films');

  File photo(String name) => File(p.join(photos.path, p.basename(name)));
  File track(String name) => File(p.join(music.path, p.basename(name)));

  File film(String name) => File(p.join(films.path, p.basename(name)));

  int get used => sizeOf(root);

  static int sizeOf(Directory d) => d.existsSync()
      ? d.listSync(recursive: true).whereType<File>().fold(0, (n, f) => n + f.lengthSync())
      : 0;
}

final filesProvider = Provider<Files>((_) => throw UnimplementedError('files'));
