import Foundation

/// What the iPhone app and the watch app send each other via WatchConnectivity.
/// Compiled into both the iPhone app and the watch app (not the share extension).
enum WatchLink {
    /// Application context (iPhone → watch): the upcoming plan days as JSON.
    static let planKey = "plan"
    /// Message (iPhone → watch): live status of a run recorded on the iPhone, as JSON.
    static let statusKey = "status"
    /// Message (watch → iPhone): a `WatchCommand` raw value.
    static let commandKey = "command"
    /// Reply (iPhone → watch): a short German note if a command could not be carried out.
    static let noteKey = "note"

    /// "5:27" for seconds per kilometer.
    static func paceText(_ secondsPerKm: Double?) -> String {
        guard let secondsPerKm, secondsPerKm.isFinite, secondsPerKm > 0, secondsPerKm < 3600 else { return "–:––" }
        let total = Int(secondsPerKm.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// "1:02:03" or "12:34".
    static func durationText(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let hours = total / 3600
        let minutes = total / 60 % 60
        let rest = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
    }

    /// "5,24 km" (German decimal comma).
    static func distanceText(_ meters: Double) -> String {
        String(format: "%.2f km", meters / 1000).replacingOccurrences(of: ".", with: ",")
    }
}

/// One plan day as the watch shows it: the main task plus the titles of its add-ons.
struct WatchPlanDay: Codable, Hashable, Identifiable {
    var date: Date
    var title: String
    var detail: String
    var minutes: Int
    /// `SessionKind` raw value, or "rest".
    var kind: String
    var isRun: Bool
    /// E.g. ["Dehnen nach dem Lauf"].
    var extras: [String]
    /// Race pace for the plan's target time, e.g. "5:27".
    var racePace: String

    var id: Date { date }
    var intervals: RunWalkIntervals? { RunWalkIntervals(parsing: detail) }
}

/// Run-walk intervals as the plan writes them: "6 × (3 Min. laufen / 1 Min. gehen)".
struct RunWalkIntervals: Codable, Hashable {
    var rounds: Int
    var runSeconds: Int
    var walkSeconds: Int

    /// Where in the intervals a given moment is.
    struct Position: Equatable {
        var isRunning: Bool
        /// 1-based.
        var round: Int
        var remaining: TimeInterval
    }

    init(rounds: Int, runSeconds: Int, walkSeconds: Int) {
        self.rounds = rounds
        self.runSeconds = runSeconds
        self.walkSeconds = walkSeconds
    }

    init?(parsing text: String) {
        guard let match = text.firstMatch(of: #/(\d+)\s*×\s*\((\d+)\s*Min\.?\s*laufen\s*/\s*(\d+)\s*Min\.?\s*gehen\)/#),
            let rounds = Int(match.output.1), let run = Int(match.output.2), let walk = Int(match.output.3)
        else { return nil }
        self.init(rounds: rounds, runSeconds: run * 60, walkSeconds: walk * 60)
    }

    var totalSeconds: TimeInterval { TimeInterval(rounds * (runSeconds + walkSeconds)) }

    /// `nil` once all rounds are done.
    func position(at elapsed: TimeInterval) -> Position? {
        guard elapsed >= 0, elapsed < totalSeconds else { return nil }
        let roundLength = TimeInterval(runSeconds + walkSeconds)
        let round = Int(elapsed / roundLength)
        let inRound = elapsed - TimeInterval(round) * roundLength
        if inRound < TimeInterval(runSeconds) {
            return Position(isRunning: true, round: round + 1, remaining: TimeInterval(runSeconds) - inRound)
        }
        return Position(isRunning: false, round: round + 1, remaining: roundLength - inRound)
    }
}

/// Live state of a run recorded on the iPhone, sent to the watch about once per second.
struct PhoneRunStatus: Codable, Equatable {
    /// "idle", "running" or "paused".
    var phase: String
    var elapsed: TimeInterval
    var distance: Double
    /// Seconds per km over the last ~30 s.
    var currentPace: Double?
    var kilometers: Int
}

/// Remote control for a run on the iPhone.
enum WatchCommand: String, Codable {
    case start, pause, resume, stop
}
