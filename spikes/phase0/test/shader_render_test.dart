import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phase0/main.dart';

/// Renders each effect offscreen, saves it for review, and checks that it drew.
Future<void> capture(WidgetTester t, GlobalKey key, String name) async {
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await b.toImage(pixelRatio: 1);
    final raw = (await image.toByteData())!.buffer.asUint8List();
    final colours = <int>{};
    for (var i = 0; i < raw.length; i += 4 * 97) {
      colours.add(raw[i] << 16 | raw[i + 1] << 8 | raw[i + 2]);
    }
    expect(colours.length, greaterThan(8), reason: '$name looks blank');
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/renders').createSync(recursive: true);
    File('build/renders/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('background halftone', (t) async {
    final p = await t.runAsync(
      () => ui.FragmentProgram.fromAsset('shaders/halftone.frag'),
    );
    final key = GlobalKey();
    await t.pumpWidget(
      Center(
        child: RepaintBoundary(
          key: key,
          child: CustomPaint(
            size: const Size(400, 580),
            painter: HalftonePainter(p!.fragmentShader(), ValueNotifier(3)),
          ),
        ),
      ),
    );
    await capture(t, key, 'halftone');
  });

  testWidgets('camera filter on a test pattern', (t) async {
    final p = await t.runAsync(
      () => ui.FragmentProgram.fromAsset('shaders/lens.frag'),
    );
    final shader = p!.fragmentShader()..setFloat(2, 10);
    final key = GlobalKey();
    await t.pumpWidget(
      Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: 400,
            height: 580,
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.shader(shader),
              child: const TestPattern(),
            ),
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 700));
    await capture(t, key, 'lens');
    await t.pumpWidget(const SizedBox());
  });
}
