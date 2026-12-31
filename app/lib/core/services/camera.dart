import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Finds the cameras. Replaced in tests.
final camerasProvider = Provider<Future<List<CameraDescription>> Function()>((_) => availableCameras);
