import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/design/art.dart';

/// Draws every photo filter, saves a sheet for review, checks none is blank.
void main() {
  testWidgets('photo filters draw', (t) async {
    await t.runAsync(Shaders.load);
    expect(Shaders.lens, isNotNull);
    t.view.physicalSize = const Size(1200, 200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: key,
          child: Wrap(
            children: [
              for (final l in Lens.values)
                SizedBox(
                  width: 200,
                  height: 200,
                  child: l == Lens.none
                      ? const _Pic()
                      : ImageFiltered(
                          imageFilter: ui.ImageFilter.shader(l.shader(Inks.all[0], 400)!),
                          child: const _Pic(),
                        ),
                ),
            ],
          ),
        ),
      ),
    );
    await t.pump();
    await t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/shots').createSync(recursive: true);
      File('build/shots/art.png').writeAsBytesSync(png!.buffer.asUint8List());
      final raw = (await img.toByteData())!;
      for (var i = 0; i < Lens.values.length; i++) {
        final colours = <int>{};
        final x0 = i * 200;
        for (var k = 0; k < 900; k++) {
          colours.add(raw.getUint32((((k * 7) % 200) * 1200 + x0 + (k * 13) % 200) * 4));
        }
        expect(colours.length, greaterThan(1), reason: 'tile $i is flat');
      }
    });
  });
}

class _Pic extends StatelessWidget {
  const _Pic();
  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(-.3, -.4),
        colors: [Color(0xFFFFFFFF), Color(0xFF3377AA), Color(0xFF110022)],
      ),
    ),
    child: Center(
      child: SizedBox(width: 60, height: 90, child: ColoredBox(color: Color(0xFFDD8855))),
    ),
  );
}
