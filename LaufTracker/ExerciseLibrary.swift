import Foundation
import SwiftData

/// Built-in exercises for runners. Seeded once on first launch;
/// the user's own exercises arrive via the share button.
enum ExerciseLibrary {

    private struct Seed {
        let title: String
        let category: ExerciseCategory
        let dosage: String
        let sketch: SketchKind?
        let details: String
        var level: Int = 1
        var replaces: String = ""
        /// Link to the original post (only for exercises picked from the user's Instagram folder).
        var sourceURL: String = ""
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

    /// Picked together with the user from their Instagram folder "Dehnenundso" (Dec 2026): each reel was
    /// watched frame by frame and judged against docs/TRAINING_KNOWLEDGE.md. They count as the user's own
    /// exercises (not built-in), so the plan prefers them and the user can edit or delete them freely.
    private static let instagramPicks: [Seed] = [
        Seed(
            title: "Peterson Step-down", category: .stabi, dosage: "3 × 10 je Bein", sketch: .stepUp,
            details:
                "Seitlich auf eine Treppenstufe stellen, das freie Bein hängt vorne neben der Stufe. Das Standbein in 3 Sekunden beugen, bis die Ferse des freien Beins den Boden darunter antippt – das Knie darf dabei über die Zehen nach vorne wandern. Wieder hochdrücken. Kräftigt den vorderen Oberschenkel nah am Knie, gut gegen Läuferknie.",
            sourceURL: "https://www.instagram.com/theresa.sz/reel/DeH-BVARqUX/"),
        Seed(
            title: "Ausfallschritt halten + Wadenheben", category: .stabi, dosage: "3 × 12 je Bein", sketch: .lunge,
            details:
                "Tiefer Ausfallschritt, das hintere Knie schwebt knapp über dem Boden. In dieser Position die Ferse des vorderen Fußes heben und langsam senken. Wenn 3 × 12 locker gehen, die Hantel auf der Seite des vorderen Beins halten – mit 6 kg starten, bis 10 kg steigern. Kräftigt Wade und Achillessehne in der Position, in der sie beim Laufen arbeiten.",
            sourceURL: "https://www.instagram.com/theresa.sz/reel/DeH-BVARqUX/"),
        Seed(
            title: "Einbeiniger Wandsitz", category: .stabi, dosage: "3 × 20–30 s je Bein", sketch: .squat,
            details:
                "Rücken an die Wand, Knie etwa 90° gebeugt. Einen Fuß vom Boden lösen und halten. Das Becken bleibt waagerecht – achte auf die Gürtellinie, nicht aufs Knie. Trainiert die Ausdauer der seitlichen Hüfte: Knie knicken oft erst am Ende eines Laufs ein, wenn sie müde wird.",
            sourceURL: "https://www.instagram.com/dreamchaserr.__/reel/DeJjeZ4o4yq/"),
        Seed(
            title: "Reverse Hyper am Bett", category: .core, dosage: "3 × 12", sketch: .superman,
            details:
                "Bäuchlings auf Bett oder Sofa, die Hüfte genau an der Kante, mit den Händen festhalten. Die gestreckten Beine bis zur Waagerechten heben, kurz halten, langsam absenken – nicht schwungvoll ins Hohlkreuz. Kräftigt unteren Rücken und Gesäß.",
            sourceURL: "https://www.instagram.com/kentstrength/reel/DgP4pbzx17n/"),
        Seed(
            title: "Knie anziehen aus dem Stütz am Bett", category: .core, dosage: "3 × 8 je Bein",
            sketch: .mountainClimber,
            details:
                "Hände am Boden, die Schienbeine liegen auf der Bettkante (Liegestützposition). Ein Knie langsam Richtung Brust ziehen, ohne dass das Becken durchhängt, und zurück. Leichter: Oberschenkel auf dem Bett, beide Unterschenkel anwinkeln. Kräftigt die Hüftbeuger aktiv – die Muskeln für den Kniehub beim Laufen.",
            sourceURL: "https://www.instagram.com/coach.pouria_/reel/DeGnFcds491/"),
        Seed(
            title: "Deep-Core-Beinarbeit auf der Rolle", category: .core, dosage: "3 × 10 je Variante",
            sketch: .deadBug,
            details:
                "Rückenlage auf der Faszienrolle wie im Video, Beine in Tischposition (Knie über der Hüfte). Abwechselnd die Fußspitzen zum Boden tippen (Toe Taps), die Beine scherenartig strecken (Scissors) und die Knie seitlich öffnen (Frog Taps). Langsam, beim Anstrengenden ausatmen, das Becken bleibt ruhig – Beine nur so weit senken, wie du das kontrollierst.",
            sourceURL: "https://www.instagram.com/melanie.fitlife/reel/DeXHjtHIV3x/"),
        Seed(
            title: "Bein-Liegestütz", category: .stabi, dosage: "3 × 10 je Bein", sketch: .plank,
            details:
                "Liegestützposition auf den Händen, ein Bein in der Luft. Das Knie des Standbeins langsam Richtung Boden beugen (du stehst auf dem Fußballen) und wieder strecken. Kräftigt den vorderen Oberschenkel und stabilisiert das Knie – im Reel aus der Reha bei Knieproblemen.",
            sourceURL: "https://www.instagram.com/physio.nikola/reel/DaBB214NV4g/"),
        Seed(
            title: "Hüft-Routine (4 Übungen)", category: .mobility, dosage: "2 Runden, je 30–45 s", sketch: nil,
            details:
                "1. 90/90-Wechsel: im Sitzen beide Knie 90° gebeugt, die Knie abwechselnd zur anderen Seite kippen.\n2. Tiefe Hocke: Hände vor dir am Boden, Gewicht langsam vor und zurück verlagern.\n3. Adduktoren-Schaukel: Vierfüßlerstand, ein Bein seitlich gestreckt, das Gesäß nach hinten schieben.\n4. Scheibenwischer: im Sitzen hinten abstützen, beide Knie gemeinsam von Seite zu Seite.\nErst mit Händen (Anfänger), dann ohne. 3 × pro Woche, nach 4 Wochen die tiefe Hocke vergleichen.",
            sourceURL: "https://www.instagram.com/alexgloeckle/reel/Df9vA68REfm/"),
        Seed(
            title: "Haltungs-Routine (6 Übungen)", category: .mobility, dosage: "ca. 5 min", sketch: nil,
            details:
                "1. Rücklings-Tischstellung: aus dem Sitz die Hüfte hochdrücken – 20 ×.\n2. Breite Vorbeuge, Hände hinter dem Kopf oder verschränkt – 60 s.\n3. Krabben-Hüftheben: aus der Hocke, Hände hinter dir, Hüfte nach vorne oben – 30 ×.\n4. 90/90-Sitz, Arme über den Kopf, Becken aufrichten – 20 ×.\n5. Kniestand, Hand am Hinterkopf, Ellbogen auf- und zudrehen (Brustwirbelsäule) – 20 ×.\n6. Kindhaltung, Arme zur Seite, Schulterblätter zusammenziehen – 40 ×.\nDieselbe Routine war gleich dreimal in deinem Ordner (markus.moves, florian.diesch, coachgreen.de).",
            sourceURL: "https://www.instagram.com/florian.diesch/reel/DdzVrO2oRMT/"),
        Seed(
            title: "Kobra mit Füßen an der Wand", category: .dehnen, dosage: "2 min", sketch: .hipFlexorStretch,
            details:
                "Bauchlage, die Füße zur Wand, die Unterschenkel an der Wand hochgestellt (Knie gebeugt). Mit den Händen den Oberkörper hochdrücken. Dehnt Hüftbeuger und vorderen Oberschenkel gleichzeitig – gut nach langem Sitzen. Drückt es im unteren Rücken, weniger hoch gehen.",
            sourceURL: "https://www.instagram.com/sophie__physio/reel/DgVt8NmN9bg/"),
        Seed(
            title: "Seitdehnung am Türrahmen", category: .dehnen, dosage: "30 s je Seite", sketch: nil,
            details:
                "In den Türrahmen stellen, mit einer Hand hoch am Rahmen festhalten und die Hüfte zur Seite schieben, bis es seitlich im Rücken zieht. Variante: Hand auf Hüfthöhe, Oberkörper nach vorne beugen. Lockert den seitlichen und unteren Rücken.",
            sourceURL: "https://www.instagram.com/jamesmoorewellness/reel/DfQLGyXimNB/"),
        Seed(
            title: "Kurzhantel-Überzug", category: .mobility, dosage: "3 × 10", sketch: nil,
            details:
                "Mit dem oberen Rücken quer auf Sofa oder Bank, Füße am Boden, Gesäß anspannen. Die Hantel mit beiden Händen über der Brust halten, Ellbogen leicht gebeugt und fest. Langsam hinter den Kopf absenken, bis es in Brust und seitlichem Rücken zieht, und zurück. Öffnet den Brustkorb gegen den Rundrücken vom Sitzen. Mit 3–5 kg anfangen; es geht um die Dehnung, nicht um viel Gewicht.",
            sourceURL: "https://www.instagram.com/maxim_mihalcea/reel/DfJ14AQtYNC/"),
    ]

    @MainActor
    static func seedIfNeeded(_ context: ModelContext) {
        insert(seeds, key: "exerciseSeedV1", firstIndex: 0, into: context)
        insert(seedsV2, key: "exerciseSeedV2", firstIndex: 100, into: context)
        insert(instagramPicks, key: "exerciseImportInstagramV1", firstIndex: 1000, asOwn: true, into: context)
        addDumbbellWeights(context)
    }

    /// The Instagram picks first went out without weights; the user then said the dumbbell goes from 3 to 10 kg.
    /// Updates the two texts once, but only where the user hasn't edited them.
    @MainActor
    private static func addDumbbellWeights(_ context: ModelContext) {
        let key = "exerciseDumbbellWeightsV1"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        let replacements = [
            (
                "Später die Hantel auf der Seite des vorderen Beins halten.",
                "Wenn 3 × 12 locker gehen, die Hantel auf der Seite des vorderen Beins halten – mit 6 kg starten, bis 10 kg steigern."
            ),
            ("Mit leichtem Gewicht anfangen.", "Mit 3–5 kg anfangen; es geht um die Dehnung, nicht um viel Gewicht."),
        ]
        let own = (try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { !$0.isBuiltIn }))) ?? []
        for exercise in own {
            for (old, new) in replacements where exercise.details.contains(old) {
                exercise.details = exercise.details.replacingOccurrences(of: old, with: new)
            }
        }
        try? context.save()
        UserDefaults.standard.set(true, forKey: key)
    }

    @MainActor
    private static func insert(
        _ list: [Seed], key: String, firstIndex: Int, asOwn: Bool = false, into context: ModelContext
    ) {
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        for (offset, seed) in list.enumerated() {
            context.insert(
                Exercise(
                    title: seed.title, category: seed.category, dosage: seed.dosage,
                    details: seed.details, sketch: seed.sketch, sourceURL: seed.sourceURL,
                    isBuiltIn: !asOwn, isNew: asOwn,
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
