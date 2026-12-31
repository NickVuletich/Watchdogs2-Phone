import Flutter
import UIKit

/// The parts of iOS that no plugin in this project covers. Every part has its
/// own channel, asks for its permission only when it is used, and answers with
/// nil or an empty list where the device cannot do it.
enum Native {
  private static var parts: [NSObject] = []

  static func register(with messenger: FlutterBinaryMessenger) {
    parts = [
      People(messenger), NowPlaying(messenger), MusicShelf(messenger), Alarms(messenger),
      PlaceAlerts(messenger), Steps(messenger), Film(messenger), Nearby(messenger),
    ]
  }

  /// The screen that can present a system sheet.
  static var top: UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let windows = scenes.flatMap(\.windows)
    var c = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController
    while let next = c?.presentedViewController { c = next }
    return c
  }
}
