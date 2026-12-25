import AVFoundation
import Accelerate
import Flutter

/// Writes frames drawn by the app into an MP4 file, then adds the music.
final class Film: NSObject {
  private let work = DispatchQueue(label: "halftone.film")
  private var writer: AVAssetWriter?
  private var input: AVAssetWriterInput?
  private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
  private var size = (w: 0, h: 0), rate: Int32 = 30
  private var target: URL?

  init(_ messenger: FlutterBinaryMessenger) {
    super.init()
    FlutterMethodChannel(name: "halftone/film", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        guard let self else { return result(false) }
        self.work.async {
          let done: (Any?) -> Void = { v in DispatchQueue.main.async { result(v) } }
          switch call.method {
          case "start": done(self.start(call.arguments as? [String: Any] ?? [:]))
          case "frame": done(self.frame(call.arguments as? [String: Any] ?? [:]))
          case "finish": self.finish(call.arguments as? [String: Any] ?? [:], done)
          case "cancel":
            self.writer?.cancelWriting()
            self.clear()
            done(true)
          default: done(FlutterMethodNotImplemented)
          }
        }
      }
  }

  private func clear() {
    writer = nil
    input = nil
    adaptor = nil
  }

  private var silent: URL { target!.deletingPathExtension().appendingPathExtension("silent.mp4") }

  private func start(_ a: [String: Any]) -> Bool {
    guard let path = a["path"] as? String, let w = a["width"] as? Int, let h = a["height"] as? Int
    else { return false }
    size = (w, h)
    rate = Int32(a["rate"] as? Int ?? 30)
    target = URL(fileURLWithPath: path)
    try? FileManager.default.removeItem(at: silent)
    guard let writer = try? AVAssetWriter(outputURL: silent, fileType: .mp4) else { return false }
    let input = AVAssetWriterInput(
      mediaType: .video,
      outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h,
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: w * h * 8],
      ])
    input.expectsMediaDataInRealTime = false
    adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h,
      ])
    writer.add(input)
    guard writer.startWriting() else { return false }
    writer.startSession(atSourceTime: .zero)
    self.writer = writer
    self.input = input
    return true
  }

  /// One picture as RGBA bytes, in the order of its number.
  private func frame(_ a: [String: Any]) -> Bool {
    guard let data = (a["pixels"] as? FlutterStandardTypedData)?.data, let n = a["n"] as? Int,
      let input, let adaptor, let pool = adaptor.pixelBufferPool, data.count == size.w * size.h * 4
    else { return false }
    var tries = 0
    while !input.isReadyForMoreMediaData {
      usleep(4000)
      tries += 1
      if tries > 1500 { return false }
    }
    var buffer: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
    guard let buffer else { return false }
    CVPixelBufferLockBaseAddress(buffer, [])
    var turned = false
    data.withUnsafeBytes { raw in
      let h = vImagePixelCount(size.h), w = vImagePixelCount(size.w)
      var from = vImage_Buffer(
        data: UnsafeMutableRawPointer(mutating: raw.baseAddress!), height: h, width: w, rowBytes: size.w * 4)
      var to = vImage_Buffer(
        data: CVPixelBufferGetBaseAddress(buffer)!, height: h, width: w,
        rowBytes: CVPixelBufferGetBytesPerRow(buffer))
      // Red and blue change places.
      turned =
        vImagePermuteChannels_ARGB8888(&from, &to, [2, 1, 0, 3], vImage_Flags(kvImageNoFlags))
        == kvImageNoError
    }
    CVPixelBufferUnlockBaseAddress(buffer, [])
    guard turned else { return false }
    return adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(n), timescale: rate))
  }

  private func finish(_ a: [String: Any], _ done: @escaping (Any?) -> Void) {
    guard let writer, let input, let target else { return done(false) }
    let silent = self.silent, music = (a["music"] as? String).map { URL(fileURLWithPath: $0) }
    input.markAsFinished()
    writer.finishWriting { [weak self] in
      let ok = writer.status == .completed
      self?.work.async { self?.clear() }
      guard ok else { return done(false) }
      try? FileManager.default.removeItem(at: target)
      guard let music else {
        return done((try? FileManager.default.moveItem(at: silent, to: target)) != nil)
      }
      Task {
        let mixed = (try? await Self.mix(silent, music, target)) ?? false
        try? FileManager.default.removeItem(at: silent)
        done(mixed)
      }
    }
  }

  /// Picture and music in one file. The music fades out over the last second.
  private static func mix(_ film: URL, _ music: URL, _ target: URL) async throws -> Bool {
    let picture = AVURLAsset(url: film), sound = AVURLAsset(url: music)
    let mix = AVMutableComposition()
    let length = try await picture.load(.duration)
    guard let v = try await picture.loadTracks(withMediaType: .video).first,
      let a = try await sound.loadTracks(withMediaType: .audio).first,
      let vt = mix.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
      let at = mix.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
    else { return false }
    let soundLength = try await sound.load(.duration)
    try vt.insertTimeRange(CMTimeRange(start: .zero, duration: length), of: v, at: .zero)
    try at.insertTimeRange(
      CMTimeRange(start: .zero, duration: CMTimeMinimum(length, soundLength)), of: a, at: .zero)
    let level = AVMutableAudioMixInputParameters(track: at)
    let second = CMTime(seconds: 1.2, preferredTimescale: 600)
    level.setVolumeRamp(
      fromStartVolume: 1, toEndVolume: 0,
      timeRange: CMTimeRange(start: CMTimeSubtract(length, second), duration: second))
    let levels = AVMutableAudioMix()
    levels.inputParameters = [level]
    guard let out = AVAssetExportSession(asset: mix, presetName: AVAssetExportPresetHighestQuality)
    else { return false }
    out.outputURL = target
    out.outputFileType = .mp4
    out.audioMix = levels
    await out.export()
    return out.status == .completed
  }
}
