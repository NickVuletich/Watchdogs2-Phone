import CoreLocation
import CoreMotion
import Flutter
import UserNotifications

#if canImport(AlarmKit)
  import AlarmKit
  import SwiftUI

  @available(iOS 26.0, *)
  struct HalftoneAlarm: AlarmMetadata {}
#endif

/// Alarms of the system, from iOS 26: they ring in silent mode and when the
/// app is closed. Older systems answer "none", and the app uses alerts.
final class Alarms: NSObject {
  init(_ messenger: FlutterBinaryMessenger) {
    super.init()
    FlutterMethodChannel(name: "halftone/alarms", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in Self.handle(call, result) }
  }

  private static func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    if call.method == "zone" { return result(TimeZone.current.identifier) }
    // In the simulator of iOS 26.5 the home screen crashes when a system alarm
    // plays its tone, so alarms are notifications there.
    #if canImport(AlarmKit) && !targetEnvironment(simulator)
      if #available(iOS 26.0, *) {
        let a = call.arguments as? [String: Any] ?? [:]
        Task { @MainActor in result(await answer(call.method, a)) }
        return
      }
    #endif
    result(call.method == "ask" ? "none" : nil)
  }

  #if canImport(AlarmKit)
    @available(iOS 26.0, *)
    private static func answer(_ method: String, _ a: [String: Any]) async -> Any? {
      let m = AlarmManager.shared
      switch method {
      case "ask":
        if m.authorizationState == .notDetermined { _ = try? await m.requestAuthorization() }
        return m.authorizationState == .authorized ? "yes" : "no"
      case "list":
        return ((try? m.alarms) ?? []).map { $0.id.uuidString.lowercased() }
      case "cancel":
        guard let id = UUID(uuidString: a["id"] as? String ?? "") else { return false }
        return (try? m.cancel(id: id)) != nil
      case "set":
        guard let id = UUID(uuidString: a["id"] as? String ?? "") else { return false }
        let schedule: Alarm.Schedule
        if let at = a["at"] as? Double {
          schedule = .fixed(Date(timeIntervalSince1970: at))
        } else {
          let names: [Locale.Weekday] = [
            .monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday,
          ]
          let days = (a["days"] as? [Int] ?? []).filter { (1...7).contains($0) }.map { names[$0 - 1] }
          schedule = .relative(
            .init(
              time: .init(hour: a["hour"] as? Int ?? 7, minute: a["minute"] as? Int ?? 0),
              repeats: days.isEmpty ? .never : .weekly(days)))
        }
        let title = LocalizedStringResource(stringLiteral: a["title"] as? String ?? "Alarm")
        let alert = AlarmPresentation.Alert(
          title: title,
          stopButton: AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.fill"))
        let look = AlarmAttributes<HalftoneAlarm>(
          presentation: AlarmPresentation(alert: alert), tintColor: .pink)
        let tone = a["sound"] as? String
        do {
          _ = try? m.cancel(id: id)
          _ = try await m.schedule(
            id: id,
            configuration: .alarm(
              schedule: schedule, attributes: look, sound: tone.map { .named($0) } ?? .default))
          return true
        } catch {
          return false
        }
      default: return FlutterMethodNotImplemented
      }
    }
  #endif
}

/// One alert when the user reaches a place, also with the app closed. iOS
/// watches the circle itself, so the app never learns the position from it.
final class PlaceAlerts: NSObject {
  init(_ messenger: FlutterBinaryMessenger) {
    super.init()
    FlutterMethodChannel(name: "halftone/places", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        let a = call.arguments as? [String: Any] ?? [:]
        guard let id = a["id"] as? Int else { return result(false) }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [String(id)])
        if call.method == "clear" { return result(true) }
        guard let lat = a["lat"] as? Double, let lon = a["lon"] as? Double,
          CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self)
        else { return result(false) }
        let circle = CLCircularRegion(
          center: CLLocationCoordinate2D(latitude: lat, longitude: lon),
          radius: a["radius"] as? Double ?? 100, identifier: "place\(id)")
        circle.notifyOnEntry = true
        circle.notifyOnExit = false
        let content = UNMutableNotificationContent()
        content.title = a["title"] as? String ?? ""
        content.body = a["body"] as? String ?? ""
        content.sound = .default
        // The same marks the alert plugin uses, so a tap opens the right page.
        content.userInfo = [
          "NotificationId": id, "payload": a["route"] as? String ?? "/", "presentAlert": true,
          "presentSound": true, "presentBadge": false, "presentBanner": true, "presentList": true,
        ]
        let request = UNNotificationRequest(
          identifier: String(id), content: content,
          trigger: UNLocationNotificationTrigger(region: circle, repeats: false))
        center.add(request) { e in DispatchQueue.main.async { result(e == nil) } }
      }
  }
}

/// Steps and metres walked since a run began.
final class Steps: NSObject, FlutterStreamHandler {
  private let pedometer = CMPedometer()

  init(_ messenger: FlutterBinaryMessenger) {
    super.init()
    FlutterEventChannel(name: "halftone/steps", binaryMessenger: messenger).setStreamHandler(self)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    guard CMPedometer.isStepCountingAvailable() else {
      return FlutterError(code: "none", message: "No step counter", details: nil)
    }
    pedometer.startUpdates(from: Date()) { d, _ in
      guard let d else { return }
      DispatchQueue.main.async {
        events(["steps": d.numberOfSteps.intValue, "metres": d.distance?.doubleValue ?? 0])
      }
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    pedometer.stopUpdates()
    return nil
  }
}
