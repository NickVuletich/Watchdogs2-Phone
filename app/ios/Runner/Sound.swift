import Flutter
import MediaPlayer

/// The lock screen and Control Center: what is playing, and their buttons.
final class NowPlaying: NSObject {
  private let channel: FlutterMethodChannel
  private var wired = false
  private var cover: (path: String, art: MPMediaItemArtwork)?

  init(_ messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "halftone/now", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      if call.method == "show", let a = call.arguments as? [String: Any] {
        self?.show(a)
      } else if call.method == "clear" {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
      }
      result(nil)
    }
  }

  private func show(_ a: [String: Any]) {
    wire()
    var info: [String: Any] = [
      MPMediaItemPropertyTitle: a["title"] as? String ?? "",
      MPMediaItemPropertyArtist: a["artist"] as? String ?? "",
      MPMediaItemPropertyAlbumTitle: a["album"] as? String ?? "",
      MPNowPlayingInfoPropertyElapsedPlaybackTime: a["at"] as? Double ?? 0,
      MPNowPlayingInfoPropertyPlaybackRate: (a["on"] as? Bool ?? false) ? 1.0 : 0.0,
    ]
    if let length = a["length"] as? Double { info[MPMediaItemPropertyPlaybackDuration] = length }
    if let art = artwork(a["cover"] as? String) { info[MPMediaItemPropertyArtwork] = art }
    MPNowPlayingInfoCenter.default().nowPlayingInfo = info
  }

  private func artwork(_ path: String?) -> MPMediaItemArtwork? {
    guard let path else { return nil }
    if cover?.path != path {
      var file = path
      if !path.hasPrefix("/") {
        let key = FlutterDartProject.lookupKey(forAsset: path)
        guard let found = Bundle.main.path(forResource: key, ofType: nil) else { return nil }
        file = found
      }
      guard let image = UIImage(contentsOfFile: file) else { return nil }
      cover = (path, MPMediaItemArtwork(boundsSize: image.size) { _ in image })
    }
    return cover?.art
  }

  private func wire() {
    if wired { return }
    wired = true
    let c = MPRemoteCommandCenter.shared()
    func on(_ command: MPRemoteCommand, _ name: String) {
      command.isEnabled = true
      command.addTarget { [weak self] _ in
        self?.channel.invokeMethod(name, arguments: nil)
        return .success
      }
    }
    on(c.playCommand, "play")
    on(c.pauseCommand, "pause")
    on(c.togglePlayPauseCommand, "toggle")
    on(c.nextTrackCommand, "next")
    on(c.previousTrackCommand, "previous")
    c.changePlaybackPositionCommand.isEnabled = true
    c.changePlaybackPositionCommand.addTarget { [weak self] e in
      guard let e = e as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
      self?.channel.invokeMethod("seek", arguments: e.positionTime)
      return .success
    }
  }
}

/// Songs in the user's own music library. Songs with a file on this phone are
/// played by the app; protected ones by the system's player, on the same page.
final class MusicShelf: NSObject {
  private let channel: FlutterMethodChannel
  private lazy var player = MPMusicPlayerController.applicationQueuePlayer
  private var timer: Timer?

  init(_ messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "halftone/shelf", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "allowed": result(MPMediaLibrary.authorizationStatus() == .authorized)
    case "ask":
      MPMediaLibrary.requestAuthorization { s in
        DispatchQueue.main.async { result(s == .authorized) }
      }
    case "songs":
      guard MPMediaLibrary.authorizationStatus() == .authorized else { return result([]) }
      DispatchQueue.global(qos: .userInitiated).async {
        let songs = (MPMediaQuery.songs().items ?? []).map { i -> [String: Any] in
          [
            "id": String(i.persistentID), "title": i.title ?? "", "artist": i.artist ?? "",
            "album": i.albumTitle ?? "", "ms": Int(i.playbackDuration * 1000),
            "url": i.assetURL?.absoluteString ?? "",
          ]
        }
        DispatchQueue.main.async { result(songs) }
      }
    case "cover":
      guard let id = UInt64(call.arguments as? String ?? "") else { return result(nil) }
      DispatchQueue.global(qos: .userInitiated).async {
        let image = Self.find(id)?.artwork?.image(at: CGSize(width: 600, height: 600))
        let data = image?.jpegData(compressionQuality: 0.85).map(FlutterStandardTypedData.init(bytes:))
        DispatchQueue.main.async { result(data) }
      }
    case "load":
      guard let id = UInt64(call.arguments as? String ?? ""), let item = Self.find(id) else {
        return result(false)
      }
      player.setQueue(with: MPMediaItemCollection(items: [item]))
      player.repeatMode = .none
      player.prepareToPlay { e in DispatchQueue.main.async { result(e == nil) } }
    case "play":
      player.play()
      watch()
      result(nil)
    case "pause":
      player.pause()
      tell()
      result(nil)
    case "seek":
      player.currentPlaybackTime = call.arguments as? Double ?? 0
      result(nil)
    case "stop":
      timer?.invalidate()
      timer = nil
      player.stop()
      result(nil)
    default: result(FlutterMethodNotImplemented)
    }
  }

  private static func find(_ id: UInt64) -> MPMediaItem? {
    let q = MPMediaQuery.songs()
    q.addFilterPredicate(MPMediaPropertyPredicate(value: id, forProperty: MPMediaItemPropertyPersistentID))
    return q.items?.first
  }

  private func watch() {
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.tell() }
  }

  private func tell() {
    let at = player.currentPlaybackTime
    channel.invokeMethod(
      "state",
      arguments: [
        "at": at.isFinite ? at : 0, "length": player.nowPlayingItem?.playbackDuration ?? 0,
        "on": player.playbackState == .playing, "ended": player.playbackState == .stopped,
      ])
    if player.playbackState != .playing {
      timer?.invalidate()
      timer = nil
    }
  }
}
