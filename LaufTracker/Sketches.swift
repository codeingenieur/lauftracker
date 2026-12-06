import SwiftUI

/// A body pose as a stick figure. Coordinates: x 0…100 (facing right), y 0…70 downwards, floor at y = 64.
/// Joints: head, neck, hip, mid (optional, spine curvature) and e/h/k/f/t (elbow, hand, knee, ankle, toes)
/// with suffix N (near side, strong) or F (far side, faded). Optional: roll = center of the foam roller.
struct Pose {
    let points: [String: CGPoint]

    init(_ spec: String) {
        var result: [String: CGPoint] = [:]
        for part in spec.split(separator: ";") {
            let fields = part.split(separator: " ")
            if fields.count == 3, let x = Double(fields[1]), let y = Double(fields[2]) {
                result[String(fields[0])] = CGPoint(x: x, y: y)
            }
        }
        points = result
    }

    subscript(_ key: String) -> CGPoint? { points[key] }
}

extension SketchKind {
    /// Suggests a matching sketch based on the title (for shared exercises).
    static func suggest(for title: String) -> SketchKind? {
        let lowered = title.lowercased()
        let isStretch = lowered.contains("dehn") || lowered.contains("stretch")
        let rules: [([String], SketchKind)] = [
            (["copenhagen", "adduktor"], .copenhagen),
            (["bulgar", "split squat"], .splitSquat),
            (["step-up", "step up", "stepup", "aufsteigen"], .stepUp),
            (["kreuzheben", "deadlift", "rdl"], .singleLegDeadlift),
            (["schienbein", "tibialis", "fußheber"], .tibialisRaise),
            (["rolle", "roller", "foam", "faszie"], .rollCalf),
            (["seitstütz", "side plank", "sideplank"], .sidePlank),
            (["plank", "unterarmstütz", "stütz"], .plank),
            (["bird dog", "birddog", "vierfüßler"], .birdDog),
            (["dead bug", "deadbug"], .deadBug),
            (["bridge", "beckenheben", "glute", "hip thrust"], .bridge),
            (["clam", "abduktion", "seitliches bein", "side leg"], .sideLegRaise),
            (["einbein", "single leg", "balance", "gleichgewicht"], .singleLegStand),
            (["lunge", "ausfall"], .lunge),
            (["squat", "kniebeuge"], .squat),
            (["hüftbeuger", "hip flexor", "psoas"], .hipFlexorStretch),
            (["hamstring", "rückseite", "beinbeuger"], .hamstringStretch),
            (["quad", "oberschenkel vorne", "oberschenkel-vorder"], .quadStretch),
            (["kindhaltung", "child"], .childPose),
            (["katze", "cat cow", "cat-cow"], .catCow),
            (["superman", "rückenstrecker"], .superman),
            (["mountain", "bergsteiger"], .mountainClimber),
        ]
        let isRolling = ["rolle", "roller", "foam", "faszie", "ausroll"].contains { lowered.contains($0) }
        if isRolling {
            if lowered.contains("rücken") || lowered.contains("back") { return .rollUpperBack }
            if lowered.contains("gesäß") || lowered.contains("glute") || lowered.contains("po ") { return .rollGlute }
            if lowered.contains("oberschenkel") || lowered.contains("quad") { return .rollQuad }
            if lowered.contains("brücke") || lowered.contains("bridge") || lowered.contains("curl") {
                return .rollerBridgeCurl
            }
            return .rollCalf
        }
        if (lowered.contains("einbein") || lowered.contains("single leg"))
            && (lowered.contains("beckenheben") || lowered.contains("bridge"))
        {
            return .singleLegBridge
        }
        if lowered.contains("wade") || lowered.contains("calf") {
            return isStretch ? .calfStretch : .calfRaise
        }
        return rules.first { rule in rule.0.contains { lowered.contains($0) } }?.1
    }
}

/// Draws an exercise as a stick figure: start and (if present) end pose with an arrow in between.
struct ExerciseSketchView: View {
    let kind: SketchKind
    var showsEnd: Bool = true

    var body: some View {
        Canvas { ctx, size in
            let end = showsEnd ? kind.endPose : nil
            let worldWidth: CGFloat = end == nil ? 100 : 210
            let scale = min(size.width / worldWidth, size.height / 70)
            let originX = (size.width - worldWidth * scale) / 2
            let originY = (size.height - 70 * scale) / 2
            let limb = max(1.5, scale * 2.4)

            func point(_ world: CGPoint, _ dx: CGFloat) -> CGPoint {
                CGPoint(x: originX + (world.x + dx) * scale, y: originY + world.y * scale)
            }
            func stroke(_ path: Path, _ color: Color, _ width: CGFloat) {
                ctx.stroke(
                    path, with: .color(color),
                    style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            func figure(_ pose: Pose, _ dx: CGFloat) {
                /// One limb or neck between two joints of this pose.
                func segment(_ fromJoint: String, _ toJoint: String, _ color: Color, _ width: CGFloat) {
                    guard let start = pose[fromJoint], let end = pose[toJoint] else { return }
                    var path = Path()
                    path.move(to: point(start, dx))
                    path.addLine(to: point(end, dx))
                    stroke(path, color, width)
                }
                let near = Color.orange
                let far = Color.orange.opacity(0.45)
                for (suffix, color) in [("F", far), ("N", near)] {
                    if suffix == "N" {
                        if let neck = pose["neck"], let hip = pose["hip"] {
                            var torso = Path()
                            torso.move(to: point(neck, dx))
                            if let mid = pose["mid"] {
                                torso.addQuadCurve(to: point(hip, dx), control: point(mid, dx))
                            } else {
                                torso.addLine(to: point(hip, dx))
                            }
                            stroke(torso, near, limb * 1.15)
                        }
                        segment("neck", "head", near, limb * 0.8)
                    }
                    segment("neck", "e" + suffix, color, limb)
                    segment("e" + suffix, "h" + suffix, color, limb)
                    segment("hip", "k" + suffix, color, limb)
                    segment("k" + suffix, "f" + suffix, color, limb)
                    segment("f" + suffix, "t" + suffix, color, limb * 0.8)
                }
                if let head = pose["head"] {
                    let center = point(head, dx)
                    let radius = 4.3 * scale
                    ctx.fill(
                        Path(
                            ellipseIn: CGRect(
                                x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)),
                        with: .color(near))
                }
                if let roll = pose["roll"] {
                    let center = point(roll, dx)
                    let radius = 4.5 * scale
                    let circle = Path(
                        ellipseIn: CGRect(
                            x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
                    ctx.fill(circle, with: .color(Color.teal.opacity(0.35)))
                    stroke(circle, Color.teal, max(1, scale * 0.8))
                }
            }

            var floor = Path()
            floor.move(to: point(CGPoint(x: 0, y: 64.8), 0))
            floor.addLine(to: point(CGPoint(x: worldWidth, y: 64.8), 0))
            stroke(floor, Color.secondary.opacity(0.4), max(1, scale * 0.5))

            func drawProps(_ dx: CGFloat) {
                let props = kind.props
                func line(_ x: CGFloat, _ top: CGFloat) {
                    var wall = Path()
                    wall.move(to: point(CGPoint(x: x, y: top), dx))
                    wall.addLine(to: point(CGPoint(x: x, y: 64), dx))
                    stroke(wall, .secondary, max(1, scale))
                }
                func block(_ x: CGFloat, _ top: CGFloat, _ width: CGFloat) {
                    let topLeft = point(CGPoint(x: x, y: top), dx)
                    let rect = CGRect(x: topLeft.x, y: topLeft.y, width: width * scale, height: (64 - top) * scale)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: scale), with: .color(Color.secondary.opacity(0.25)))
                }
                if props.contains("wall") { line(88, 8) }
                if props.contains("wallBack") { line(34, 4) }
                if props.contains("bench") { block(6, 50, 22) }
                if props.contains("step") { block(56, 57, 26) }
            }

            drawProps(0)
            figure(kind.startPose, 0)
            if let end {
                var arrow = Path()
                arrow.move(to: point(CGPoint(x: 96, y: 35), 0))
                arrow.addLine(to: point(CGPoint(x: 112, y: 35), 0))
                arrow.move(to: point(CGPoint(x: 107, y: 31), 0))
                arrow.addLine(to: point(CGPoint(x: 112, y: 35), 0))
                arrow.addLine(to: point(CGPoint(x: 107, y: 39), 0))
                stroke(arrow, .secondary, max(1, scale * 0.8))
                drawProps(110)
                figure(end, 110)
            }
        }
        .accessibilityLabel("Skizze: \(kind.title)")
    }
}
