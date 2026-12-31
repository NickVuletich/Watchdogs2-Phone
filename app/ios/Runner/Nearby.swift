import Flutter
import MultipeerConnectivity
import UIKit

/// A game with one other phone close by, over Bluetooth or the same Wi-Fi.
/// Both people choose to play, the first to find the other invites, and the
/// connection is encrypted. Only the moves of the game are sent.
final class Nearby: NSObject, MCSessionDelegate, MCNearbyServiceAdvertiserDelegate,
  MCNearbyServiceBrowserDelegate
{
  private let channel: FlutterMethodChannel
  private var session: MCSession?
  private var advertiser: MCNearbyServiceAdvertiser?
  private var browser: MCNearbyServiceBrowser?
  private var me = MCPeerID(displayName: "Player")
  private var key = ""
  private static let kind = "halftone-duel"

  init(_ messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "halftone/nearby", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "start": self?.start(call.arguments as? String ?? "Player")
      case "send":
        if let s = self?.session, let text = call.arguments as? String, !s.connectedPeers.isEmpty {
          try? s.send(Data(text.utf8), toPeers: s.connectedPeers, with: .reliable)
        }
      case "stop": self?.stop()
      default: return result(FlutterMethodNotImplemented)
      }
      result(nil)
    }
  }

  private func start(_ name: String) {
    stop()
    // Names over 63 bytes are refused by the system.
    var short = name
    while short.utf8.count > 60 { short.removeLast() }
    me = MCPeerID(displayName: short.isEmpty ? "Player" : short)
    key = UUID().uuidString
    let s = MCSession(peer: me, securityIdentity: nil, encryptionPreference: .required)
    s.delegate = self
    session = s
    advertiser = MCNearbyServiceAdvertiser(peer: me, discoveryInfo: ["key": key], serviceType: Self.kind)
    advertiser?.delegate = self
    advertiser?.startAdvertisingPeer()
    browser = MCNearbyServiceBrowser(peer: me, serviceType: Self.kind)
    browser?.delegate = self
    browser?.startBrowsingForPeers()
  }

  private func quiet() {
    advertiser?.stopAdvertisingPeer()
    browser?.stopBrowsingForPeers()
    advertiser = nil
    browser = nil
  }

  private func stop() {
    quiet()
    session?.delegate = nil
    session?.disconnect()
    session = nil
  }

  private func tell(_ what: String, _ value: Any? = nil) {
    DispatchQueue.main.async { self.channel.invokeMethod(what, arguments: value) }
  }

  func browser(
    _ browser: MCNearbyServiceBrowser, foundPeer peer: MCPeerID, withDiscoveryInfo info: [String: String]?
  ) {
    // Only one of the two invites, or both would wait for each other.
    guard let session, session.connectedPeers.isEmpty, let other = info?["key"], key < other else { return }
    browser.invitePeer(peer, to: session, withContext: nil, timeout: 20)
  }

  func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {}
  func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
    tell("blocked")
  }

  func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {
    tell("blocked")
  }

  func advertiser(
    _ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID,
    withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void
  ) {
    let free = session?.connectedPeers.isEmpty ?? false
    invitationHandler(free, free ? session : nil)
  }

  func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
    if state == .connected {
      DispatchQueue.main.async { self.quiet() }
      // The one with the smaller key deals the board.
      tell("joined", ["name": peerID.displayName])
    } else if state == .notConnected {
      tell("left")
    }
  }

  func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
    if data.count < 4096, let text = String(data: data, encoding: .utf8) { tell("got", text) }
  }

  func session(
    _ session: MCSession, didReceive stream: InputStream, withName streamName: String,
    fromPeer peerID: MCPeerID
  ) {}
  func session(
    _ session: MCSession, didStartReceivingResourceWithName resourceName: String,
    fromPeer peerID: MCPeerID, with progress: Progress
  ) {}
  func session(
    _ session: MCSession, didFinishReceivingResourceWithName resourceName: String,
    fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?
  ) {}
}
