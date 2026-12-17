// Run from the repository root with swift Tools/Icon.swift.
import AppKit

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8,
                        bytesPerRow: 4096, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let gradient = CGGradient(colorsSpace: space, colors: [
    CGColor(red: 0.14, green: 0.49, blue: 1, alpha: 1),
    CGColor(red: 0.07, green: 0.20, blue: 0.83, alpha: 1)
] as CFArray, locations: [0, 1])!
context.drawLinearGradient(gradient, start: CGPoint(x: 380, y: 1024),
                          end: CGPoint(x: 580, y: 0), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
context.setStrokeColor(CGColor(gray: 1, alpha: 1))
context.setLineCap(.round)
context.setLineWidth(101)
context.setLineJoin(.round)
context.move(to: .init(x: 188, y: 259))
context.addLine(to: .init(x: 286, y: 741))
context.addQuadCurve(to: .init(x: 344, y: 746), control: .init(x: 304, y: 817))
context.addLine(to: .init(x: 512, y: 439))
context.addLine(to: .init(x: 680, y: 746))
context.addQuadCurve(to: .init(x: 738, y: 741), control: .init(x: 720, y: 817))
context.addLine(to: .init(x: 836, y: 259))
context.strokePath()
for (x,y) in [(188,259), (512,439), (836,259)] {
    context.setFillColor(CGColor(gray: 1, alpha: 1))
    context.fillEllipse(in: CGRect(x:x-87,y:y-87,width:174,height:174))
    context.setFillColor(CGColor(red:0.09, green:0.32, blue:0.91, alpha:1))
    context.fillEllipse(in: CGRect(x:x-39,y:y-39,width:78,height:78))
}
let image = NSBitmapImageRep(cgImage: context.makeImage()!)
try image.representation(using: .png, properties: [:])!.write(
    to: URL(fileURLWithPath: "Metro/Assets.xcassets/AppIcon.appiconset/Metro.png"))
