// Cut a head out of a photo: Vision person mask, cropped to the head, trimmed just under the chin.
//   swift reels/tools/cutout.swift <in.jpg|png> <out.png> [size]
import AppKit
import CoreImage
import Vision

let args = CommandLine.arguments
guard args.count >= 3 else { print("usage: cutout in out [size]"); exit(1) }
let size = args.count > 3 ? Int(args[3])! : 512
guard let src = NSImage(contentsOfFile: args[1]),
      let cg = src.cgImage(forProposedRect: nil, context: nil, hints: nil) else { print("cannot read input"); exit(1) }
let W = CGFloat(cg.width), H = CGFloat(cg.height)

let handler = VNImageRequestHandler(cgImage: cg)
let fg = VNGenerateForegroundInstanceMaskRequest()
let face = VNDetectFaceLandmarksRequest()
try handler.perform([fg, face])
guard let obs = fg.results?.first, let f = face.results?.first else { print("no person or face found"); exit(1) }
let maskBuf = try obs.generateScaledMaskForImage(forInstances: obs.allInstances, from: handler)

// face box in pixel coords (Vision origin is bottom-left)
let fb = f.boundingBox
let fx = fb.minX * W, fw = fb.width * W, fy = fb.minY * H, fh = fb.height * H
// chin: lowest face-contour point if available, else box bottom
var chinY = fy
if let pts = f.landmarks?.faceContour?.normalizedPoints, !pts.isEmpty {
  chinY = fy + (pts.map { $0.y }.min() ?? 0) * fh
}
print(String(format: "face %.0fx%.0f at %.0f,%.0f chin y %.0f", fw, fh, fx, fy, chinY))

let ci = CIImage(cgImage: cg)
var mask = CIImage(cvPixelBuffer: maskBuf)
// keep only rows above the chin, with a short feather
let cut = max(chinY, fy) - fh * 0.01, feather = fh * 0.035
let ramp = CIFilter(name: "CILinearGradient", parameters: [
  "inputPoint0": CIVector(x: 0, y: cut + feather), "inputColor0": CIColor.white,
  "inputPoint1": CIVector(x: 0, y: cut), "inputColor1": CIColor.black])!.outputImage!.cropped(to: ci.extent)
mask = CIFilter(name: "CIMultiplyCompositing", parameters: [kCIInputImageKey: mask, kCIInputBackgroundImageKey: ramp])!.outputImage!
let out = CIFilter(name: "CIBlendWithMask", parameters: [
  kCIInputImageKey: ci, kCIInputBackgroundImageKey: CIImage.empty(), kCIInputMaskImageKey: mask])!.outputImage!

// square crop around head + hair
let side = max(fw * 1.9, fh * 1.9)
let cx = fx + fw / 2
let top = min(H, fy + fh + fh * 0.75)
let bottom = cut - fh * 0.02
let s = max(side, top - bottom)
let rect = CGRect(x: cx - s / 2, y: bottom, width: s, height: s).intersection(ci.extent)
let ctx = CIContext()
let scale = CGFloat(size) / max(rect.width, rect.height)
let scaled = out.cropped(to: rect).transformed(by: CGAffineTransform(scaleX: scale, y: scale).translatedBy(x: -rect.minX, y: -rect.minY))
guard let outCG = ctx.createCGImage(scaled, from: CGRect(x: 0, y: 0, width: rect.width * scale, height: rect.height * scale)) else { exit(1) }
let rep = NSBitmapImageRep(cgImage: outCG)
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
print("wrote \(args[2]) \(outCG.width)x\(outCG.height)")
