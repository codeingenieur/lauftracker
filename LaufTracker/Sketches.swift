import SwiftUI

/// Eine Körperhaltung als Strichfigur. Koordinatensystem: x 0…100 (Blick nach rechts), y 0…70 nach unten, Boden bei y = 64.
/// Gelenke: head, neck, hip, mid (optional, Krümmung der Wirbelsäule) sowie e/h/k/f/t (Ellbogen, Hand, Knie, Knöchel, Zehen)
/// mit Suffix N (nahe Seite, kräftig) oder F (ferne Seite, blasser). Optional: roll = Mittelpunkt der Faszienrolle.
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
    /// Schlägt anhand des Titels eine passende Skizze vor (für geteilte Übungen).
    static func suggest(for title: String) -> SketchKind? {
        let t = title.lowercased()
        let isStretch = t.contains("dehn") || t.contains("stretch")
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
        let isRolling = ["rolle", "roller", "foam", "faszie", "ausroll"].contains { t.contains($0) }
        if isRolling {
            if t.contains("rücken") || t.contains("back") { return .rollUpperBack }
            if t.contains("gesäß") || t.contains("glute") || t.contains("po ") { return .rollGlute }
            if t.contains("oberschenkel") || t.contains("quad") { return .rollQuad }
            if t.contains("brücke") || t.contains("bridge") || t.contains("curl") { return .rollerBridgeCurl }
            return .rollCalf
        }
        if (t.contains("einbein") || t.contains("single leg")) && (t.contains("beckenheben") || t.contains("bridge")) {
            return .singleLegBridge
        }
        if t.contains("wade") || t.contains("calf") {
            return isStretch ? .calfStretch : .calfRaise
        }
        return rules.first { rule in rule.0.contains { t.contains($0) } }?.1
    }
}

/// Zeichnet eine Übung als Strichfigur: Start- und (falls vorhanden) Endposition mit Pfeil dazwischen.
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

            func point(_ p: CGPoint, _ dx: CGFloat) -> CGPoint {
                CGPoint(x: originX + (p.x + dx) * scale, y: originY + p.y * scale)
            }
            func stroke(_ path: Path, _ color: Color, _ width: CGFloat) {
                ctx.stroke(path, with: .color(color),
                           style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            func segment(_ pose: Pose, _ a: String, _ b: String, _ dx: CGFloat, _ color: Color, _ width: CGFloat) {
                guard let pa = pose[a], let pb = pose[b] else { return }
                var path = Path()
                path.move(to: point(pa, dx))
                path.addLine(to: point(pb, dx))
                stroke(path, color, width)
            }
            func figure(_ pose: Pose, _ dx: CGFloat) {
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
                        segment(pose, "neck", "head", dx, near, limb * 0.8)
                    }
                    segment(pose, "neck", "e" + suffix, dx, color, limb)
                    segment(pose, "e" + suffix, "h" + suffix, dx, color, limb)
                    segment(pose, "hip", "k" + suffix, dx, color, limb)
                    segment(pose, "k" + suffix, "f" + suffix, dx, color, limb)
                    segment(pose, "f" + suffix, "t" + suffix, dx, color, limb * 0.8)
                }
                if let head = pose["head"] {
                    let c = point(head, dx)
                    let r = 4.3 * scale
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)),
                             with: .color(near))
                }
                if let roll = pose["roll"] {
                    let c = point(roll, dx)
                    let r = 4.5 * scale
                    let circle = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
                    ctx.fill(circle, with: .color(Color.teal.opacity(0.35)))
                    stroke(circle, Color.teal, max(1, scale * 0.8))
                }
            }

            var floor = Path()
            floor.move(to: point(CGPoint(x: 0, y: 64.8), 0))
            floor.addLine(to: point(CGPoint(x: worldWidth, y: 64.8), 0))
            stroke(floor, Color.secondary.opacity(0.4), max(1, scale * 0.5))

            func props(_ dx: CGFloat) {
                let p = kind.props
                func line(_ x: CGFloat, _ top: CGFloat) {
                    var wall = Path()
                    wall.move(to: point(CGPoint(x: x, y: top), dx))
                    wall.addLine(to: point(CGPoint(x: x, y: 64), dx))
                    stroke(wall, .secondary, max(1, scale))
                }
                func block(_ x: CGFloat, _ top: CGFloat, _ width: CGFloat) {
                    let a = point(CGPoint(x: x, y: top), dx)
                    let rect = CGRect(x: a.x, y: a.y, width: width * scale, height: (64 - top) * scale)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: scale), with: .color(Color.secondary.opacity(0.25)))
                }
                if p.contains("wall") { line(88, 8) }
                if p.contains("wallBack") { line(34, 4) }
                if p.contains("bench") { block(6, 50, 22) }
                if p.contains("step") { block(56, 57, 26) }
            }

            props(0)
            figure(kind.startPose, 0)
            if let end {
                var arrow = Path()
                arrow.move(to: point(CGPoint(x: 96, y: 35), 0))
                arrow.addLine(to: point(CGPoint(x: 112, y: 35), 0))
                arrow.move(to: point(CGPoint(x: 107, y: 31), 0))
                arrow.addLine(to: point(CGPoint(x: 112, y: 35), 0))
                arrow.addLine(to: point(CGPoint(x: 107, y: 39), 0))
                stroke(arrow, .secondary, max(1, scale * 0.8))
                props(110)
                figure(end, 110)
            }
        }
        .accessibilityLabel("Skizze: \(kind.title)")
    }
}
