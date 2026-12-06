import Foundation
import SwiftData

/// Built-in exercises for runners. Seeded once on first launch;
/// the user's own exercises arrive via the share button.
enum ExerciseLibrary {

    private struct Seed {
        let title: String
        let category: ExerciseCategory
        let dosage: String
        let sketch: SketchKind
        let details: String
        var level: Int = 1
        var replaces: String = ""
    }

    private static let seeds: [Seed] = [
        // Core
        Seed(
            title: "Unterarmstütz", category: .core, dosage: "3 × 30–45 s", sketch: .plank,
            details:
                "Unterarme unter den Schultern, Körper bildet eine gerade Linie von Kopf bis Ferse. Bauch und Po anspannen, das Becken weder durchhängen lassen noch hochschieben. Ruhig weiteratmen."
        ),
        Seed(
            title: "Seitstütz", category: .core, dosage: "2 × 30 s je Seite", sketch: .sidePlank,
            details:
                "Seitlich auf den Unterarm stützen, Ellbogen unter der Schulter. Hüfte anheben, bis Kopf, Becken und Füße in einer Linie sind. Oberen Arm nach oben strecken. Leichter: unteres Knie am Boden lassen."
        ),
        Seed(
            title: "Dead Bug", category: .core, dosage: "3 × 10 je Seite", sketch: .deadBug,
            details:
                "Rückenlage, Arme zur Decke, Knie und Hüfte im rechten Winkel. Lendenwirbelsäule in den Boden drücken. Langsam einen Arm und das gegenüberliegende Bein Richtung Boden strecken, zurück, Seite wechseln. Der untere Rücken bleibt die ganze Zeit am Boden."
        ),
        Seed(
            title: "Vierfüßlerstand diagonal", category: .core, dosage: "3 × 10 je Seite", sketch: .birdDog,
            details:
                "Hände unter den Schultern, Knie unter der Hüfte. Einen Arm nach vorn und das gegenüberliegende Bein nach hinten strecken, bis beide waagerecht sind. Kurz halten, zurück, Seite wechseln. Das Becken bleibt gerade – nicht kippen."
        ),
        Seed(
            title: "Bergsteiger", category: .core, dosage: "3 × 30 s", sketch: .mountainClimber,
            details:
                "Hoher Stütz auf den Händen, Körper gerade. Abwechselnd ein Knie Richtung Brust ziehen. Erst langsam und sauber, dann zügiger. Die Hüfte bleibt tief."
        ),
        Seed(
            title: "Superman", category: .core, dosage: "3 × 12", sketch: .superman,
            details:
                "Bauchlage, Arme nach vorn gestreckt. Arme, Brust und Beine gleichzeitig leicht anheben, 2 Sekunden halten, ablegen. Blick zum Boden, der Nacken bleibt lang."
        ),
        // Stability
        Seed(
            title: "Beckenheben", category: .stabi, dosage: "3 × 15", sketch: .bridge,
            details:
                "Rückenlage, Füße hüftbreit aufgestellt. Po anspannen und das Becken heben, bis Knie, Hüfte und Schultern eine Linie bilden. Oben kurz halten, langsam absenken. Steigerung: einbeinig."
        ),
        Seed(
            title: "Einbeinstand", category: .stabi, dosage: "3 × 45 s je Bein", sketch: .singleLegStand,
            details:
                "Auf einem Bein stehen, Knie leicht gebeugt, das andere Knie nach vorn anheben. Becken gerade halten. Steigerung: Augen schließen oder auf einem Kissen stehen. Trainiert genau die Stabilität, die du bei jedem Laufschritt brauchst."
        ),
        Seed(
            title: "Ausfallschritt", category: .stabi, dosage: "3 × 10 je Bein", sketch: .lunge,
            details:
                "Großer Schritt nach vorn, beide Knie beugen, bis das hintere Knie knapp über dem Boden ist. Das vordere Knie bleibt über dem Fuß und knickt nicht nach innen. Kraftvoll zurück in den Stand."
        ),
        Seed(
            title: "Kniebeuge", category: .stabi, dosage: "3 × 15", sketch: .squat,
            details:
                "Füße schulterbreit, Po nach hinten unten schieben wie beim Hinsetzen. Knie zeigen in Richtung der Zehen, Fersen bleiben am Boden, Rücken gerade. So tief, wie es sauber geht."
        ),
        Seed(
            title: "Wadenheben", category: .stabi, dosage: "3 × 15 je Bein", sketch: .calfRaise,
            details:
                "Auf einem Bein, z. B. auf einer Treppenstufe, langsam auf die Zehenspitzen drücken und kontrolliert wieder absenken. Wichtig für Achillessehne und Schienbein."
        ),
        Seed(
            title: "Seitliches Beinheben", category: .stabi, dosage: "3 × 15 je Seite", sketch: .sideLegRaise,
            details:
                "Seitenlage, Körper gestreckt. Das obere Bein gestreckt anheben, Fußspitze zeigt nach vorn, nicht zur Decke. Langsam senken. Stärkt die seitliche Hüfte – beugt Knieproblemen vor."
        ),
        // Stretching
        Seed(
            title: "Wade dehnen", category: .dehnen, dosage: "2 × 30 s je Seite", sketch: .calfStretch,
            details:
                "Mit den Händen an einer Wand abstützen, ein Bein weit nach hinten stellen. Die hintere Ferse bleibt am Boden, das Knie gestreckt. Becken Richtung Wand schieben, bis die Wade zieht."
        ),
        Seed(
            title: "Beinrückseite dehnen", category: .dehnen, dosage: "2 × 30 s je Seite", sketch: .hamstringStretch,
            details:
                "Ein Bein gestreckt nach vorn auf die Ferse stellen, Zehenspitze zeigt nach oben. Mit geradem Rücken aus der Hüfte nach vorn neigen, bis die Oberschenkelrückseite zieht."
        ),
        Seed(
            title: "Oberschenkel vorne dehnen", category: .dehnen, dosage: "2 × 30 s je Seite", sketch: .quadStretch,
            details:
                "Im Stand einen Fuß greifen und die Ferse Richtung Po ziehen. Knie zeigen nach unten und bleiben nebeneinander, Becken leicht nach vorn schieben. Zum Gleichgewicht an einer Wand festhalten."
        ),
        Seed(
            title: "Hüftbeuger dehnen", category: .dehnen, dosage: "2 × 30 s je Seite", sketch: .hipFlexorStretch,
            details:
                "Halbkniestand: ein Knie am Boden, der andere Fuß vorn aufgestellt. Oberkörper aufrecht, Po anspannen und die Hüfte langsam nach vorn schieben, bis es vorn an der Hüfte des hinteren Beins zieht."
        ),
        // Mobility
        Seed(
            title: "Katze-Kuh", category: .mobility, dosage: "10 × langsam", sketch: .catCow,
            details:
                "Vierfüßlerstand. Beim Ausatmen den Rücken rund machen und das Kinn zur Brust nehmen, beim Einatmen ins leichte Hohlkreuz gehen und nach vorn schauen. Fließend im Atemrhythmus."
        ),
        Seed(
            title: "Kindhaltung", category: .mobility, dosage: "60 s", sketch: .childPose,
            details:
                "Aus dem Kniestand mit dem Po zu den Fersen sinken, Oberkörper auf den Oberschenkeln ablegen und die Arme weit nach vorn strecken. Tief in den unteren Rücken atmen."
        ),
    ]

    /// Version 2: harder bodyweight variants (no weights) and foam rolling.
    private static let seedsV2: [Seed] = [
        // Level 2 – replaces the easier exercise in the plan from week 5
        Seed(
            title: "Einbeiniges Beckenheben", category: .stabi, dosage: "3 × 10 je Bein", sketch: .singleLegBridge,
            details:
                "Wie das normale Beckenheben, aber ein Bein ist gestreckt in der Luft. Über die Ferse des Standbeins hochdrücken, das Becken bleibt waagerecht und kippt nicht zur Seite. 3 Sekunden absenken.",
            level: 2, replaces: "Beckenheben"),
        Seed(
            title: "Bulgarische Kniebeuge", category: .stabi, dosage: "3 × 8 je Bein", sketch: .splitSquat,
            details:
                "Hinteren Fuß mit dem Spann auf Sofa oder Stuhl legen, vorderer Fuß gut einen Schritt davor. Langsam senkrecht nach unten sinken, bis der vordere Oberschenkel fast waagerecht ist. Das vordere Knie bleibt über dem Fuß. Eine der besten Beinübungen ohne Gewichte.",
            level: 2, replaces: "Ausfallschritt"),
        Seed(
            title: "Step-up", category: .stabi, dosage: "3 × 10 je Bein", sketch: .stepUp,
            details:
                "Einen Fuß komplett auf eine Treppenstufe oder einen stabilen Stuhl stellen. Nur mit diesem Bein nach oben drücken, das andere Knie oben nach vorn ziehen. Langsam und kontrolliert wieder absteigen – nicht mit dem unteren Fuß abstoßen.",
            level: 2, replaces: "Kniebeuge"),
        Seed(
            title: "Einbeiniges Kreuzheben", category: .stabi, dosage: "3 × 8 je Bein", sketch: .singleLegDeadlift,
            details:
                "Auf einem Bein stehen, Knie leicht gebeugt. Mit geradem Rücken nach vorn kippen, das freie Bein gestreckt nach hinten heben, bis Oberkörper und Bein fast waagerecht sind. Hüfte bleibt parallel zum Boden. Langsam zurück. Trainiert Gesäß, Beinrückseite und Balance zugleich.",
            level: 2, replaces: "Einbeinstand"),
        Seed(
            title: "Copenhagen-Seitstütz", category: .core, dosage: "3 × 15–20 s je Seite", sketch: .copenhagen,
            details:
                "Seitstütz auf dem Unterarm, das obere Bein liegt mit der Innenseite des Knies (leichter) oder des Knöchels (schwerer) auf dem Sofa. Becken heben, bis der Körper gerade ist. Das untere Bein hängt locker. Stärkt die Innenseite der Oberschenkel.",
            level: 2, replaces: "Seitstütz"),
        Seed(
            title: "Beinbeuger-Brücke auf der Rolle", category: .stabi, dosage: "3 × 10", sketch: .rollerBridgeCurl,
            details:
                "Rückenlage, Fersen auf der Faszienrolle. Becken anheben und die Rolle mit den Fersen Richtung Po ziehen, dann langsam wieder ausstrecken – das Becken bleibt dabei oben. Kräftigt die Oberschenkelrückseite.",
            level: 2),
        // Level 1 – from the start
        Seed(
            title: "Schienbeinheben", category: .stabi, dosage: "3 × 15", sketch: .tibialisRaise,
            details:
                "Mit dem Rücken an die Wand lehnen, Füße eine Fußlänge vor der Wand. Die Fußspitzen so weit wie möglich hochziehen, kurz halten, langsam absenken. Beugt Schienbeinschmerzen vor – gerade für Laufeinsteiger wichtig."
        ),
        // Foam roller
        Seed(
            title: "Waden ausrollen", category: .faszien, dosage: "60 s je Bein", sketch: .rollCalf,
            details:
                "Im Sitzen eine Wade auf die Rolle legen, mit den Händen hinter dem Körper abstützen und das Becken anheben. Langsam zwischen Knöchel und Kniekehle hin und her rollen. Mehr Druck: das andere Bein darüberlegen."
        ),
        Seed(
            title: "Oberschenkel vorne ausrollen", category: .faszien, dosage: "60 s", sketch: .rollQuad,
            details:
                "Unterarmstütz, die Rolle liegt unter den Oberschenkeln. Langsam zwischen Hüfte und knapp oberhalb der Knie rollen. Bauch fest, kein Hohlkreuz."
        ),
        Seed(
            title: "Gesäß ausrollen", category: .faszien, dosage: "60 s je Seite", sketch: .rollGlute,
            details:
                "Auf die Rolle setzen, einen Knöchel auf das andere Knie legen und leicht zur Seite des angewinkelten Beins kippen. Mit kleinen Bewegungen über das Gesäß rollen."
        ),
        Seed(
            title: "Oberen Rücken ausrollen", category: .faszien, dosage: "60 s", sketch: .rollUpperBack,
            details:
                "Rückenlage, Rolle quer unter den Schulterblättern, Hände am Hinterkopf. Becken leicht anheben und langsam bis zur Mitte des Rückens rollen – nicht über den unteren Rücken."
        ),
    ]

    @MainActor
    static func seedIfNeeded(_ context: ModelContext) {
        insert(seeds, key: "exerciseSeedV1", firstIndex: 0, into: context)
        insert(seedsV2, key: "exerciseSeedV2", firstIndex: 100, into: context)
    }

    @MainActor
    private static func insert(_ list: [Seed], key: String, firstIndex: Int, into context: ModelContext) {
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        for (offset, seed) in list.enumerated() {
            context.insert(
                Exercise(
                    title: seed.title, category: seed.category, dosage: seed.dosage,
                    details: seed.details, sketch: seed.sketch, isBuiltIn: true,
                    sortIndex: firstIndex + offset, level: seed.level,
                    replacesTitle: seed.replaces))
        }
        try? context.save()
        UserDefaults.standard.set(true, forKey: key)
    }
}

/// Picks up exercises saved via the share button (share extension).
enum ShareImporter {
    /// Plain links become exercises right away. Shares with screenshot text or a caption are returned
    /// instead, so the user can pick the individual exercises in `ImportReviewView`.
    @MainActor
    static func importPending(into context: ModelContext) -> (imported: Int, toReview: [ImportSource]) {
        var toReview: [ImportSource] = []
        var imported = 0
        for share in SharedStore.takeAll() {
            if let source = ImportSource(share: share) {
                toReview.append(source)
                continue
            }
            imported += 1
            let category = ExerciseCategory(rawValue: share.category) ?? .core
            context.insert(
                Exercise(
                    title: share.title.isEmpty ? "Neue Übung" : share.title,
                    category: category,
                    details: share.note,
                    sketch: SketchKind.suggest(for: share.title + " " + share.note),
                    sourceURL: share.url,
                    isNew: true))
        }
        if imported > 0 { try? context.save() }
        return (imported, toReview)
    }
}
