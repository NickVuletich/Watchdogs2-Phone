import ContactsUI
import Flutter
import MessageUI

/// Picks entries from the address book and opens the system's message sheet.
/// The picker runs outside the app: only the chosen people are handed over, so
/// no permission is needed. The user sends every message themselves.
final class People: NSObject, CNContactPickerDelegate, MFMessageComposeViewControllerDelegate {
  private var answer: FlutterResult?

  init(_ messenger: FlutterBinaryMessenger) {
    super.init()
    FlutterMethodChannel(name: "halftone/people", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    guard let top = Native.top else { return result(nil) }
    switch call.method {
    case "pick":
      finish(nil)
      answer = result
      let picker = CNContactPickerViewController()
      picker.delegate = self
      top.present(picker, animated: true)
    case "message":
      guard MFMessageComposeViewController.canSendText(), let a = call.arguments as? [String: Any]
      else { return result("none") }
      finish(nil)
      answer = result
      let sheet = MFMessageComposeViewController()
      sheet.messageComposeDelegate = self
      sheet.recipients = a["to"] as? [String]
      sheet.body = a["body"] as? String
      if MFMessageComposeViewController.canSendAttachments() {
        for path in a["files"] as? [String] ?? [] {
          sheet.addAttachmentURL(URL(fileURLWithPath: path), withAlternateFilename: nil)
        }
      }
      top.present(sheet, animated: true)
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func finish(_ value: Any?) {
    answer?(value)
    answer = nil
  }

  func contactPickerDidCancel(_ picker: CNContactPickerViewController) { finish([]) }

  func contactPicker(_ picker: CNContactPickerViewController, didSelect contacts: [CNContact]) {
    finish(contacts.map { c -> [String: Any] in
      let name = CNContactFormatter.string(from: c, style: .fullName) ?? c.organizationName
      var one: [String: Any] = [
        "id": c.identifier, "name": name,
        "phone": c.phoneNumbers.first?.value.stringValue ?? "",
        "email": c.emailAddresses.first.map { $0.value as String } ?? "",
      ]
      if let picture = c.thumbnailImageData { one["photo"] = FlutterStandardTypedData(bytes: picture) }
      return one
    })
  }

  func messageComposeViewController(
    _ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult
  ) {
    controller.dismiss(animated: true)
    finish(result == .sent ? "sent" : result == .failed ? "failed" : "cancelled")
  }
}
