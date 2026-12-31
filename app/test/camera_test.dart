import 'dart:async';
import 'dart:math';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/services/photos.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import 'phone.dart';

/// A camera that keeps count of how often it is opened and closed.
class FakeCamera extends CameraPlatform {
  int made = 0, open = 0, most = 0;
  final zooms = <double>[], lights = <double>[];
  final flashes = <FlashMode>[];
  final directions = <CameraLensDirection>[];

  /// The cameras that were opened, in order.
  final names = <String>[];

  /// Set to hold the permission question open.
  Completer<void>? question;
  String? refuse;

  @override
  Future<int> createCameraWithSettings(CameraDescription d, MediaSettings s) async {
    expect(s.enableAudio, isFalse, reason: 'the microphone is never asked for');
    await question?.future;
    if (refuse != null) throw PlatformException(code: refuse!, message: 'no');
    directions.add(d.lensDirection);
    names.add(d.name);
    open++;
    most = max(most, open);
    return ++made;
  }

  @override
  Future<int> createCamera(CameraDescription d, ResolutionPreset? r, {bool enableAudio = false}) =>
      createCameraWithSettings(d, MediaSettings(resolutionPreset: r, enableAudio: enableAudio));
  @override
  Future<void> initializeCamera(
    int id, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async {}
  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int id) =>
      Stream.value(CameraInitializedEvent(id, 1600, 1200, ExposureMode.auto, true, FocusMode.auto, true));
  @override
  Stream<CameraErrorEvent> onCameraError(int id) => StreamController<CameraErrorEvent>().stream;
  @override
  Stream<CameraClosingEvent> onCameraClosing(int id) => const Stream.empty();
  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() => const Stream.empty();
  @override
  Future<double> getMinZoomLevel(int id) async => 1;
  @override
  Future<double> getMaxZoomLevel(int id) async => 40;
  @override
  Future<void> setZoomLevel(int id, double z) async => zooms.add(z);
  @override
  Future<double> getExposureOffsetStepSize(int id) async => 0;
  @override
  Future<double> getMinExposureOffset(int id) async => -8;
  @override
  Future<double> getMaxExposureOffset(int id) async => 8;
  @override
  Future<double> setExposureOffset(int id, double v) async {
    lights.add(v);
    return v;
  }

  @override
  Future<void> setFlashMode(int id, FlashMode m) async => flashes.add(m);
  @override
  Future<void> setFocusPoint(int id, Point<double>? p) async {}
  @override
  Future<void> setExposurePoint(int id, Point<double>? p) async {}
  @override
  Widget buildPreview(int id) => const ColoredBox(color: Color(0xFF336699));
  @override
  Future<XFile> takePicture(int id) async => XFile.fromData(
    img.encodeJpg(img.Image(width: 160, height: 120)..clear(img.ColorRgb8(200, 80, 40))),
    name: 'a.jpg',
  );
  @override
  Future<void> dispose(int id) async => open--;
}

void main() {
  const cams = [
    CameraDescription(name: 'back', lensDirection: CameraLensDirection.back, sensorOrientation: 90),
    CameraDescription(name: 'front', lensDirection: CameraLensDirection.front, sensorOrientation: 270),
  ];

  testWidgets('a phone with two lenses on the back opens the plain one, and .5x takes the wide one', (
    t,
  ) async {
    const wide = CameraDescription(
      name: 'ultra',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
      lensType: CameraLensType.ultraWide,
    );
    const plain = CameraDescription(
      name: 'wide',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
      lensType: CameraLensType.wide,
    );
    final cam = CameraPlatform.instance = FakeCamera();
    final p = await Phone.start(t, cameras: [wide, plain, cams[1]]);
    await p.open('/app/cam');
    expect(cam.names, ['wide']);
    await p.tap('.5x');
    expect((cam.names.last, cam.zooms.last, cam.open), ('ultra', 1, 1));
    await p.shot('cam_wide');
    await p.tap('2x');
    expect((cam.names.last, cam.zooms.last), ('wide', 2));
    await p.tap(find.bySemanticsLabel('Switch camera'));
    expect(cam.names.last, 'front');
    expect(find.text('.5x'), findsNothing);
  });

  testWidgets('live camera: zoom, flash, switch, photo, background', (t) async {
    final cam = CameraPlatform.instance = FakeCamera();
    final p = await Phone.start(t, cameras: cams);
    await p.open('/app/cam');
    expect(find.text('TEST SCENE'), findsNothing);
    expect(cam.open, 1);
    await p.tap('2x');
    expect(cam.zooms.last, 2);
    await p.tap(find.bySemanticsLabel('Flash: off'));
    expect(cam.flashes.last, FlashMode.auto);
    await p.shot('cam_live');
    // A tap sets the focus, a pull upwards makes it brighter.
    final middle = t.getCenter(find.byType(AspectRatio).first);
    await t.tapAt(middle);
    await t.pump(const Duration(milliseconds: 400));
    final pull = await t.startGesture(middle);
    for (var i = 0; i < 6; i++) {
      await pull.moveBy(const Offset(0, -15));
      await t.pump(const Duration(milliseconds: 16));
    }
    await pull.up();
    expect(cam.lights, isNotEmpty);
    expect(cam.lights.last, inInclusiveRange(.2, 2), reason: 'brighter, within two stops');
    await p.settle(2400);
    // A swipe goes to the next filter.
    await t.fling(find.byType(AspectRatio).first, const Offset(-160, 0), 900);
    await p.settle(1500);
    await p.tap('Square');
    await p.tap(find.bySemanticsLabel('Switch camera'));
    expect(cam.directions, [CameraLensDirection.back, CameraLensDirection.front]);
    await p.tap(find.bySemanticsLabel('Take photo'));
    for (var i = 0; i < 40 && p.container.read(photosProvider).isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
    final photo = p.container.read(photosProvider).single;
    expect(photo.scene, isFalse);
    expect(photo.lens.index, 1, reason: 'the filter that was swiped to');
    // The camera gives 160 by 120, the square is its middle.
    expect(photo.edit.crop.width * 160, closeTo(photo.edit.crop.height * 120, .5));

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await p.settle();
    expect(cam.open, 0, reason: 'released in the background');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await p.settle();
    expect(cam.open, 1);
    await p.open('/');
    expect(cam.open, 0, reason: 'released when leaving');
    expect(cam.most, 1, reason: 'never two at once');
  });

  testWidgets('the permission question does not open the camera twice', (t) async {
    final cam = CameraPlatform.instance = FakeCamera()..question = Completer();
    final p = await Phone.start(t, cameras: cams);
    await p.open('/app/cam');
    // iOS pauses the app while its question is on screen.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await p.settle();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    cam.question!.complete();
    await p.settle();
    expect((cam.made, cam.open), (1, 1));
  });

  testWidgets('a refused camera is explained', (t) async {
    CameraPlatform.instance = FakeCamera()..refuse = 'CameraAccessDenied';
    final p = await Phone.start(t, cameras: cams);
    await p.open('/app/cam');
    expect(find.text('The camera is not allowed'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
  });
}
