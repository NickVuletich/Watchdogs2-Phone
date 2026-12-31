import 'package:flutter/services.dart';

/// Calls into ios/Runner/Native.swift. Null means the device has no such part,
/// or refused. Android and the tests always get null.
Future<T?> native<T>(MethodChannel channel, String method, [Object? args]) async {
  try {
    final r = await channel.invokeMethod<Object?>(method, args);
    return r is T ? r : null;
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}
