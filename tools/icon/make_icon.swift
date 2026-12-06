// Draws the app icon (1024×1024 PNG) with CoreGraphics.
// Usage: swift tools/icon/make_icon.swift <output-dir> [variant …]
// Variants: runner, number (the current icon), route. Also writes preview.png (all variants with iOS corners).
import AppKit
import CoreGraphics
import CoreText

let iconSize: CGFloat = 1024
let sRGB = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

/// A color from a 0xRRGGBB value.
func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("❌ \(message)\n".utf8))
    exit(1)
}

/// An opaque sRGB bitmap context; exits with a message if CoreGraphics refuses.
func makeContext(width: Int, height: Int) -> CGContext {
    guard
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: sRGB, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { fail("could not create a \(width)×\(height) bitmap context") }
    return context
}

/// Fills the whole context with a linear gradient between two points.
func fillGradient(_ context: CGContext, _ colors: [UInt32], from start: CGPoint, to end: CGPoint) {
    guard
        let gradient = CGGradient(
            colorsSpace: sRGB, colors: colors.map { rgb($0) } as CFArray, locations: nil)
    else { fail("could not create gradient") }
    context.drawLinearGradient(
        gradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

/// Strokes a polyline with round caps and joins.
func stroke(_ context: CGContext, _ points: [CGPoint], width: CGFloat, color: CGColor) {
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.setLineWidth(width)
    context.setStrokeColor(color)
    context.beginPath()
    context.addLines(between: points)
    context.strokePath()
}

/// How a line of text is set.
struct TextStyle {
    var size: CGFloat
    var weight: NSFont.Weight
    var color: CGColor
    var italic = false
    var kern: CGFloat = 0
}

/// Draws one line of text centered on `center`.
func drawText(_ context: CGContext, _ string: String, style: TextStyle, center: CGPoint) {
    var font = NSFont.systemFont(ofSize: style.size, weight: style.weight)
    if style.italic {
        font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
    }
    let attributed = NSAttributedString(
        string: string,
        attributes: [
            .font: font, .foregroundColor: NSColor(cgColor: style.color) ?? .white, .kern: style.kern,
        ])
    let line = CTLineCreateWithAttributedString(attributed)
    let bounds = CTLineGetImageBounds(line, context)
    context.saveGState()
    if style.italic {  // the system font has no true italic, so shear it
        context.translateBy(x: center.x, y: center.y)
        context.concatenate(CGAffineTransform(a: 1, b: 0, c: 0.2, d: 1, tx: 0, ty: 0))
        context.translateBy(x: -center.x, y: -center.y)
    }
    context.textPosition = CGPoint(x: center.x - bounds.midX, y: center.y - bounds.midY)
    CTLineDraw(line, context)
    context.restoreGState()
}

// MARK: - Runner (dynamic figure with speed lines)

func drawRunnerFigure(_ context: CGContext, color: CGColor, offset: CGPoint) {
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: offset.x + x, y: offset.y + y) }
    let limb: CGFloat = 78
    // back arm and back leg (same color keeps the figure clean)
    stroke(context, [point(560, 640), point(450, 590), point(395, 500)], width: limb, color: color)
    stroke(context, [point(500, 430), point(420, 300), point(270, 250)], width: limb, color: color)
    // torso
    stroke(context, [point(560, 640), point(500, 430)], width: limb * 1.15, color: color)
    // front leg and front arm
    stroke(context, [point(500, 430), point(660, 360), point(640, 170)], width: limb, color: color)
    stroke(context, [point(560, 640), point(680, 560), point(760, 650)], width: limb, color: color)
    // head
    context.setFillColor(color)
    context.fillEllipse(in: CGRect(x: offset.x + 600 - 62, y: offset.y + 790 - 62, width: 124, height: 124))
}

func drawSpeedLines(_ context: CGContext, color: CGColor) {
    for (y, startX, endX) in [(640.0, 150.0, 330.0), (520.0, 90.0, 290.0), (400.0, 150.0, 300.0)] {
        stroke(context, [CGPoint(x: startX, y: y), CGPoint(x: endX, y: y)], width: 34, color: color)
    }
}

func drawRunner(_ context: CGContext) {
    fillGradient(
        context, [0xFFB320, 0xFF6A00, 0xE8204E], from: CGPoint(x: 0, y: iconSize), to: CGPoint(x: iconSize, y: 0))
    // soft glow behind the figure
    context.setFillColor(rgb(0xFFFFFF, 0.13))
    context.fillEllipse(in: CGRect(x: 250, y: 140, width: 640, height: 640))
    drawSpeedLines(context, color: rgb(0xFFFFFF, 0.85))
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: rgb(0x7A1020, 0.45))
    context.beginTransparencyLayer(auxiliaryInfo: nil)  // one shadow for the whole figure, not per stroke
    drawRunnerFigure(context, color: rgb(0xFFFFFF), offset: CGPoint(x: 40, y: 0))
    context.endTransparencyLayer()
    context.restoreGState()
}

// MARK: - 21,1 (the distance as eye-catcher)

func drawNumber(_ context: CGContext) {
    fillGradient(context, [0x1B1F3B, 0x2A1E5C], from: CGPoint(x: 0, y: iconSize), to: CGPoint(x: iconSize, y: 0))
    // running-track swoosh: three lanes
    context.setLineCap(.round)
    for (lane, color) in [0xFF3D6E, 0xFF7A1A, 0xFFC531].enumerated() {
        let drop = CGFloat(lane) * 56
        context.setStrokeColor(rgb(UInt32(color)))
        context.setLineWidth(40)
        context.beginPath()
        context.move(to: CGPoint(x: -40, y: 250 - drop))
        context.addCurve(
            to: CGPoint(x: iconSize + 40, y: 330 - drop), control1: CGPoint(x: 300, y: 80 - drop),
            control2: CGPoint(x: 700, y: 420 - drop))
        context.strokePath()
    }
    let style = TextStyle(size: 360, weight: .black, color: rgb(0xFFFFFF), italic: true, kern: -12)
    drawText(context, "21,1", style: style, center: CGPoint(x: 512, y: 620))
}

// MARK: - Route (GPS track to the finish)

func drawRoute(_ context: CGContext) {
    fillGradient(
        context, [0x00C2A8, 0x0077FF, 0x3B2DBF], from: CGPoint(x: 0, y: iconSize), to: CGPoint(x: iconSize, y: 0))
    let path = CGMutablePath()
    path.move(to: CGPoint(x: 190, y: 190))
    path.addCurve(to: CGPoint(x: 520, y: 430), control1: CGPoint(x: 420, y: 150), control2: CGPoint(x: 260, y: 430))
    path.addCurve(to: CGPoint(x: 760, y: 760), control1: CGPoint(x: 820, y: 430), control2: CGPoint(x: 560, y: 760))
    context.setLineCap(.round)
    context.setLineJoin(.round)
    // shadow, white track, dotted orange line
    for (color, width) in [(rgb(0x000000, 0.18), 110.0), (rgb(0xFFFFFF), 80.0)] {
        context.addPath(path)
        context.setStrokeColor(color)
        context.setLineWidth(width)
        context.strokePath()
    }
    context.addPath(path)
    context.setStrokeColor(rgb(0xFF7A1A))
    context.setLineWidth(26)
    context.setLineDash(phase: 0, lengths: [1, 60])
    context.strokePath()
    context.setLineDash(phase: 0, lengths: [])
    // start point
    context.setFillColor(rgb(0xFFFFFF))
    context.fillEllipse(in: CGRect(x: 120, y: 120, width: 140, height: 140))
    context.setFillColor(rgb(0xFF7A1A))
    context.fillEllipse(in: CGRect(x: 155, y: 155, width: 70, height: 70))
    // finish flag: pole plus a 4×3 checkerboard
    let flagBase = CGPoint(x: 760, y: 760)
    stroke(context, [flagBase, CGPoint(x: flagBase.x, y: flagBase.y + 190)], width: 26, color: rgb(0xFFFFFF))
    let cell: CGFloat = 40
    for row in 0..<3 {
        for column in 0..<4 {
            context.setFillColor((row + column) % 2 == 0 ? rgb(0xFFFFFF) : rgb(0x1B1F3B))
            context.fill(
                CGRect(
                    x: flagBase.x + 12 + CGFloat(column) * cell, y: flagBase.y + 190 - CGFloat(row + 1) * cell,
                    width: cell, height: cell))
        }
    }
}

// MARK: - Output

let variants: [String: (CGContext) -> Void] = ["runner": drawRunner, "number": drawNumber, "route": drawRoute]

func render(_ name: String) -> CGImage {
    guard let draw = variants[name] else { fail("unknown variant \(name); use \(variants.keys.sorted())") }
    let context = makeContext(width: Int(iconSize), height: Int(iconSize))
    draw(context)
    guard let image = context.makeImage() else { fail("could not render \(name)") }
    return image
}

func savePNG(_ image: CGImage, _ path: String) {
    guard let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
        fail("could not encode \(path)")
    }
    do {
        try data.write(to: URL(fileURLWithPath: path))
    } catch {
        fail("could not write \(path): \(error.localizedDescription)")
    }
}

/// All variants side by side: large with iOS corners and small (home screen size).
func savePreview(_ images: [CGImage], _ path: String) {
    let padding: CGFloat = 40
    let large: CGFloat = 400
    let small: CGFloat = 120
    let width = Int(padding + CGFloat(images.count) * (large + padding))
    let height = Int(padding * 3 + large + small)
    let preview = makeContext(width: width, height: height)
    preview.setFillColor(rgb(0xEDEDF2))
    preview.fill(CGRect(x: 0, y: 0, width: width, height: height))
    for (index, image) in images.enumerated() {
        let left = padding + CGFloat(index) * (large + padding)
        for rect in [
            CGRect(x: left, y: padding * 2 + small, width: large, height: large),
            CGRect(x: left + (large - small) / 2, y: padding, width: small, height: small),
        ] {
            let corner = rect.width * 0.2237  // iOS icon corner radius
            preview.saveGState()
            preview.addPath(CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil))
            preview.clip()
            preview.interpolationQuality = .high
            preview.draw(image, in: rect)
            preview.restoreGState()
        }
    }
    guard let image = preview.makeImage() else { fail("could not render the preview") }
    savePNG(image, path)
}

let arguments = CommandLine.arguments.dropFirst()
guard let outputDir = arguments.first else {
    print("Usage: make_icon.swift <output-dir> [variant …]")
    exit(1)
}
let names = arguments.count > 1 ? Array(arguments.dropFirst()) : ["runner", "number", "route"]
try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

var images: [CGImage] = []
for name in names {
    let image = render(name)
    images.append(image)
    savePNG(image, "\(outputDir)/icon-\(name).png")
}
savePreview(images, "\(outputDir)/preview.png")
print("✅ \(names.joined(separator: ", ")) → \(outputDir)")
