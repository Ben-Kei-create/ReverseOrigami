import AppKit

// Measure the center of the screenshot, excluding labels and the paper background.
func coverage(_ scene: String) -> Int {
  guard
    let image = NSImage(contentsOfFile: "Screenshots/\(scene).png")?.cgImage(
      forProposedRect: nil, context: nil, hints: nil)
  else { fatalError("Missing \(scene)") }
  let n = 256
  var pixels = [UInt8](repeating: 0, count: n * n * 4)
  pixels.withUnsafeMutableBytes { bytes in
    let ctx = CGContext(
      data: bytes.baseAddress, width: n, height: n, bitsPerComponent: 8,
      bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: n, height: n))
  }
  var rows = [String]()
  for y in stride(from: 180, through: 76, by: -8) {
    var row = ""
    for x in stride(from: 4, to: n, by: 8) {
      let i = (y * n + x) * 4
      let r = Int(pixels[i])
      let g = Int(pixels[i + 1])
      let b = Int(pixels[i + 2])
      if g > r + 20 && g > b && g < 135 {
        row += "G"
      } else if r > 200 && g > 200 {
        row += "."
      } else if g < 50 {
        row += "K"
      } else if g > r {
        row += "g"
      } else {
        row += "o"
      }
    }
    rows.append(row)
  }
  print("::notice::\(scene) sample: " + rows.joined(separator: "/"))
  var green = 0
  for y in 92..<164 {
    for x in 32..<224 {
      let i = (y * n + x) * 4
      let r = Int(pixels[i])
      let g = Int(pixels[i + 1])
      let b = Int(pixels[i + 2])
      if g > r + 20 && g > b && g < 135 { green += 1 }
    }
  }
  return green * 100 / (72 * 192)
}
var failed = false
for scene in ["duel", "endless", "lesson", "fold"] {
  let percent = coverage(scene)
  print("::notice::\(scene) dark green coverage: \(percent)%")
  if scene != "fold" && percent < 55 { failed = true }
}
if failed {
  print("::error::Board color or screen readiness check failed")
  exit(1)
}
