// A small path tracer for the artwork of this app. Scenes are solid shapes
// written as distance functions in the .metal files next to this file.
//
//   swiftc -O render.swift -o render
//   ./render cars.metal <out folder> <scene> <width> <height> <samples> <yaw,...> [key=value ...]
//
// Writes PNG files with a transparent background, named <scene>_<yaw>.png.
import CoreGraphics
import Foundation
import ImageIO
import Metal
import UniformTypeIdentifiers
import simd

struct Params {
  var size = SIMD2<UInt32>(0, 0)
  var frame: UInt32 = 0
  var flags: UInt32 = 0
  var eye = SIMD4<Float>(0, 0, 0, 0)
  var at = SIMD4<Float>(0, 0, 0, 0)
  /// Yaw, field of view, shadow strength, free number for the scene.
  var set = SIMD4<Float>(0, 0, 0, 0)
  var color = SIMD4<Float>(1, 1, 1, 1)
}

let a = CommandLine.arguments
guard a.count >= 8 else { fatalError("usage: render file.metal out scene w h samples yaws [key=value]") }
let here = URL(fileURLWithPath: a[1]).deletingLastPathComponent()
let scene = Int32(a[3])!, w = Int(a[4])!, h = Int(a[5])!, samples = Int(a[6])!
let yaws = a[7].split(separator: ",").map { Float($0)! }
var opt: [String: String] = [:]
for s in a.dropFirst(8) {
  let kv = s.split(separator: "=", maxSplits: 1).map(String.init)
  opt[kv[0]] = kv[1]
}
func nums(_ k: String, _ d: [Float]) -> [Float] {
  opt[k].map { $0.split(separator: ",").map { Float($0)! } } ?? d
}

let dev = MTLCreateSystemDefaultDevice()!, queue = dev.makeCommandQueue()!
let common = try String(contentsOf: here.appendingPathComponent("trace.metal"), encoding: .utf8)
let own = try String(contentsOf: URL(fileURLWithPath: a[1]), encoding: .utf8)
let co = MTLCompileOptions()
co.mathMode = .fast
let lib = try dev.makeLibrary(source: common.replacingOccurrences(of: "//SCENES", with: own), options: co)
let consts = MTLFunctionConstantValues()
var sc = scene
consts.setConstantValue(&sc, type: .int, index: 0)
let pipe = try dev.makeComputePipelineState(function: lib.makeFunction(name: "trace", constantValues: consts))
let light = dev.makeBuffer(length: w * h * 16)!, shade = dev.makeBuffer(length: w * h * 16)!

for yaw in yaws {
  memset(light.contents(), 0, light.length)
  memset(shade.contents(), 0, shade.length)
  var p = Params()
  p.size = SIMD2(UInt32(w), UInt32(h))
  let e = nums("eye", [0, 1.7, 9]), t = nums("at", [0, 0.6, 0]), c = nums("color", [1, 1, 1])
  p.eye = SIMD4(e[0], e[1], e[2], 0)
  p.at = SIMD4(t[0], t[1], t[2], 0)
  p.set = SIMD4(yaw * .pi / 180, nums("fov", [24])[0], nums("shadow", [0.8])[0], nums("free", [0])[0])
  p.color = SIMD4(c[0], c[1], c[2], 1)
  p.flags = UInt32(nums("flags", [0])[0])
  for i in 0..<samples {
    p.frame = UInt32(i)
    let cb = queue.makeCommandBuffer()!, en = cb.makeComputeCommandEncoder()!
    en.setComputePipelineState(pipe)
    en.setBuffer(light, offset: 0, index: 0)
    en.setBuffer(shade, offset: 0, index: 1)
    en.setBytes(&p, length: MemoryLayout<Params>.stride, index: 2)
    en.dispatchThreads(
      MTLSize(width: w, height: h, depth: 1),
      threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1))
    en.endEncoding()
    cb.commit()
    if i % 8 == 7 || i == samples - 1 { cb.waitUntilCompleted() }
    if let err = cb.error { fatalError("\(err)") }
  }
  let L = light.contents().bindMemory(to: SIMD4<Float>.self, capacity: w * h)
  let S = shade.contents().bindMemory(to: SIMD4<Float>.self, capacity: w * h)
  let expose = nums("expose", [1])[0]
  var px = [UInt8](repeating: 0, count: w * h * 4)
  for i in 0..<(w * h) {
    let n = max(S[i].w, 1), cover = L[i].w / n
    var rgb = SIMD3(L[i].x, L[i].y, L[i].z) / n * expose
    // Filmic curve (Narkowicz 2015), then sRGB.
    if cover > 0 {
      let u = rgb / cover
      let m = (u * (2.51 * u + 0.03)) / (u * (2.43 * u + 0.59) + 0.14)
      let k = simd_clamp(m, SIMD3(repeating: 0), SIMD3(repeating: 1))
      rgb = SIMD3(pow(k.x, 1 / 2.2), pow(k.y, 1 / 2.2), pow(k.z, 1 / 2.2)) * cover
    }
    let ground = S[i].y > 0 ? min(S[i].x / S[i].y, 1) * p.set.z * (S[i].z / n) : 0
    let alpha = min(cover + ground, 1)
    px[i * 4] = UInt8(max(0, min(1, rgb.x)) * 255 + 0.5)
    px[i * 4 + 1] = UInt8(max(0, min(1, rgb.y)) * 255 + 0.5)
    px[i * 4 + 2] = UInt8(max(0, min(1, rgb.z)) * 255 + 0.5)
    px[i * 4 + 3] = UInt8(alpha * 255 + 0.5)
  }
  let ctx = CGContext(
    data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  let name = "\(opt["name"] ?? String(scene))_\(Int(yaw)).png"
  let url = URL(fileURLWithPath: a[2]).appendingPathComponent(name)
  let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
  CGImageDestinationAddImage(d, ctx.makeImage()!, nil)
  CGImageDestinationFinalize(d)
}
