// Draws the app icon (1024×1024 PNG) with CoreGraphics.
// Usage: swift tools/icon/make_icon.swift <output-dir> [variant …]
// Variants: runner, number (the current icon), route. Also writes preview.png (all variants with iOS corners).
import AppKit
import CoreGraphics
import CoreText

let iconSize: CGFloat = 1024

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(
        red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

func makeContext(_ size: Int) -> CGContext {
    CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
}

func gradient(_ c: CGContext, _ colors: [UInt32], from: CGPoint, to: CGPoint) {
    let g = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
        colors: colors.map { rgb($0) } as CFArray, locations: nil)!
    c.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

func stroke(_ c: CGContext, _ pts: [CGPoint], width: CGFloat, color: CGColor) {
    c.setLineCap(.round)
    c.setLineJoin(.round)
    c.setLineWidth(width)
    c.setStrokeColor(color)
    c.beginPath()
    c.addLines(between: pts)
    c.strokePath()
}

func text(
    _ c: CGContext, _ s: String, size: CGFloat, weight: NSFont.Weight, color: CGColor,
    center: CGPoint, italic: Bool = false, kern: CGFloat = 0
) {
    var font = NSFont.systemFont(ofSize: size, weight: weight)
    if italic {
        font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
    }
    let attr = NSAttributedString(
        string: s,
        attributes: [
            .font: font, .foregroundColor: NSColor(cgColor: color)!, .kern: kern,
        ])
    let line = CTLineCreateWithAttributedString(attr)
    let b = CTLineGetImageBounds(line, c)
    c.saveGState()
    if italic {  // the system font has no true italic, so shear it
        c.translateBy(x: center.x, y: center.y)
        c.concatenate(CGAffineTransform(a: 1, b: 0, c: 0.2, d: 1, tx: 0, ty: 0))
        c.translateBy(x: -center.x, y: -center.y)
    }
    c.textPosition = CGPoint(x: center.x - b.midX, y: center.y - b.midY)
    CTLineDraw(line, c)
    c.restoreGState()
}

// MARK: - Runner (dynamic figure with speed lines)
func runner(_ c: CGContext, color: CGColor, scale k: CGFloat = 1, offset o: CGPoint = .zero) {
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: o.x + x * k, y: o.y + y * k) }
    let w: CGFloat = 78 * k
    // back arm and back leg (same color keeps the figure clean)
    stroke(c, [p(560, 640), p(450, 590), p(395, 500)], width: w, color: color)
    stroke(c, [p(500, 430), p(420, 300), p(270, 250)], width: w, color: color)
    // torso
    stroke(c, [p(560, 640), p(500, 430)], width: w * 1.15, color: color)
    // front leg and front arm
    stroke(c, [p(500, 430), p(660, 360), p(640, 170)], width: w, color: color)
    stroke(c, [p(560, 640), p(680, 560), p(760, 650)], width: w, color: color)
    // head
    c.setFillColor(color)
    c.fillEllipse(in: CGRect(x: o.x + (600 - 62) * k, y: o.y + (790 - 62) * k, width: 124 * k, height: 124 * k))
}

func speedLines(_ c: CGContext, color: CGColor) {
    for (y, x0, x1) in [(640.0, 150.0, 330.0), (520.0, 90.0, 290.0), (400.0, 150.0, 300.0)] {
        stroke(c, [CGPoint(x: x0, y: y), CGPoint(x: x1, y: y)], width: 34, color: color)
    }
}

func drawRunner(_ c: CGContext) {
    gradient(c, [0xFFB320, 0xFF6A00, 0xE8204E], from: CGPoint(x: 0, y: iconSize), to: CGPoint(x: iconSize, y: 0))
    // soft glow behind the figure
    c.setFillColor(rgb(0xFFFFFF, 0.13))
    c.fillEllipse(in: CGRect(x: 250, y: 140, width: 640, height: 640))
    speedLines(c, color: rgb(0xFFFFFF, 0.85))
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: rgb(0x7A1020, 0.45))
    c.beginTransparencyLayer(auxiliaryInfo: nil)  // one shadow for the whole figure, not per stroke
    runner(c, color: rgb(0xFFFFFF), offset: CGPoint(x: 40, y: 0))
    c.endTransparencyLayer()
    c.restoreGState()
}

// MARK: - 21,1 (the distance as eye-catcher)
func drawNumber(_ c: CGContext) {
    gradient(c, [0x1B1F3B, 0x2A1E5C], from: CGPoint(x: 0, y: iconSize), to: CGPoint(x: iconSize, y: 0))
    // running-track swoosh
    c.setLineCap(.round)
    for (i, col) in [0xFF3D6E, 0xFF7A1A, 0xFFC531].enumerated() {
        let d = CGFloat(i) * 56
        c.setStrokeColor(rgb(UInt32(col)))
        c.setLineWidth(40)
        c.beginPath()
        c.move(to: CGPoint(x: -40, y: 250 - d))
        c.addCurve(
            to: CGPoint(x: iconSize + 40, y: 330 - d), control1: CGPoint(x: 300, y: 80 - d),
            control2: CGPoint(x: 700, y: 420 - d))
        c.strokePath()
    }
    text(
        c, "21,1", size: 360, weight: .black, color: rgb(0xFFFFFF), center: CGPoint(x: 512, y: 620), italic: true,
        kern: -12)
}

// MARK: - Route (GPS track to the finish)
func drawRoute(_ c: CGContext) {
    gradient(c, [0x00C2A8, 0x0077FF, 0x3B2DBF], from: CGPoint(x: 0, y: iconSize), to: CGPoint(x: iconSize, y: 0))
    let path = CGMutablePath()
    path.move(to: CGPoint(x: 190, y: 190))
    path.addCurve(to: CGPoint(x: 520, y: 430), control1: CGPoint(x: 420, y: 150), control2: CGPoint(x: 260, y: 430))
    path.addCurve(to: CGPoint(x: 760, y: 760), control1: CGPoint(x: 820, y: 430), control2: CGPoint(x: 560, y: 760))
    c.setLineCap(.round)
    c.setLineJoin(.round)
    c.addPath(path)
    c.setStrokeColor(rgb(0x000000, 0.18))
    c.setLineWidth(110)
    c.strokePath()
    c.addPath(path)
    c.setStrokeColor(rgb(0xFFFFFF))
    c.setLineWidth(80)
    c.strokePath()
    c.addPath(path)
    c.setStrokeColor(rgb(0xFF7A1A))
    c.setLineWidth(26)
    c.setLineDash(phase: 0, lengths: [1, 60])
    c.strokePath()
    c.setLineDash(phase: 0, lengths: [])
    // start point
    c.setFillColor(rgb(0xFFFFFF))
    c.fillEllipse(in: CGRect(x: 120, y: 120, width: 140, height: 140))
    c.setFillColor(rgb(0xFF7A1A))
    c.fillEllipse(in: CGRect(x: 155, y: 155, width: 70, height: 70))
    // finish flag
    let fx: CGFloat = 760
    let fy: CGFloat = 760
    stroke(c, [CGPoint(x: fx, y: fy), CGPoint(x: fx, y: fy + 190)], width: 26, color: rgb(0xFFFFFF))
    let cell: CGFloat = 40
    for r in 0..<3 {
        for col in 0..<4 {
            c.setFillColor((r + col) % 2 == 0 ? rgb(0xFFFFFF) : rgb(0x1B1F3B))
            c.fill(
                CGRect(x: fx + 12 + CGFloat(col) * cell, y: fy + 190 - CGFloat(r + 1) * cell, width: cell, height: cell)
            )
        }
    }
}

let variants: [String: (CGContext) -> Void] = ["runner": drawRunner, "number": drawNumber, "route": drawRoute]

func render(_ name: String) -> CGImage {
    let c = makeContext(Int(iconSize))
    variants[name]!(c)
    return c.makeImage()!
}

func savePNG(_ img: CGImage, _ path: String) {
    let rep = NSBitmapImageRep(cgImage: img)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

let args = CommandLine.arguments.dropFirst()
guard let out = args.first else {
    print("Usage: make_icon.swift <output-dir> [variant …]")
    exit(1)
}
let names = args.count > 1 ? Array(args.dropFirst()) : ["runner", "number", "route"]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)

var imgs: [CGImage] = []
for n in names {
    let img = render(n)
    imgs.append(img)
    savePNG(img, "\(out)/icon-\(n).png")
}
// Preview: large with iOS corners + small (home screen size)
let pad: CGFloat = 40
let big: CGFloat = 400
let small: CGFloat = 120
let pw = Int(pad + CGFloat(imgs.count) * (big + pad))
let ph = Int(pad * 3 + big + small)
let pc = CGContext(
    data: nil, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
pc.setFillColor(rgb(0xEDEDF2))
pc.fill(CGRect(x: 0, y: 0, width: pw, height: ph))
for (i, img) in imgs.enumerated() {
    let x = pad + CGFloat(i) * (big + pad)
    for (rect) in [
        CGRect(x: x, y: pad * 2 + small, width: big, height: big),
        CGRect(x: x + (big - small) / 2, y: pad, width: small, height: small),
    ] {
        pc.saveGState()
        pc.addPath(
            CGPath(
                roundedRect: rect, cornerWidth: rect.width * 0.2237, cornerHeight: rect.width * 0.2237, transform: nil))
        pc.clip()
        pc.interpolationQuality = .high
        pc.draw(img, in: rect)
        pc.restoreGState()
    }
}
savePNG(pc.makeImage()!, "\(out)/preview.png")
print("✅ \(names.joined(separator: ", ")) → \(out)")
