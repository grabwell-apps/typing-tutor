import Foundation

/// How much time a faster typing speed would save, for the same amount of text.
/// Our own model: the user types for `dailyMinutes` a day at their current net speed; at the target speed
/// the same words take proportionally less time. A working week is 5 days; a working year is 230 days of 8 hours.
public struct TimeSavings: Equatable, Sendable {
    public let currentWPM: Double
    public let targetWPM: Double
    public let dailyMinutes: Double
    public let minutesPerDay: Double
    public let hoursPerWeek: Double
    public let workingDaysPerYear: Double

    public static let workingDaysInYear = 230.0
    public static let hoursInWorkingDay = 8.0

    /// Returns nil when the current speed is too low to project from.
    public static func estimate(currentWPM: Double, gain: Double = 10, dailyMinutes: Double = 60) -> TimeSavings? {
        guard currentWPM >= 5, gain > 0, dailyMinutes > 0 else { return nil }
        let target = (currentWPM + gain).rounded()
        let perDay = dailyMinutes * (1 - currentWPM / target)
        return TimeSavings(currentWPM: currentWPM, targetWPM: target, dailyMinutes: dailyMinutes,
                           minutesPerDay: perDay,
                           hoursPerWeek: perDay * 5 / 60,
                           workingDaysPerYear: perDay * workingDaysInYear / 60 / hoursInWorkingDay)
    }
}

/// Session history as CSV, for spreadsheets.
public enum StatsExport {
    public static func csv(_ sessions: [SessionRecord]) -> String {
        let iso = ISO8601DateFormatter()
        var lines = ["Date,Type,Title,Duration (s),Gross WPM,Net WPM,Accuracy (%),Errors,Uncorrected errors,Backspaces,Keystrokes,Rhythm,Passed"]
        for s in sessions.sorted(by: { $0.date < $1.date }) {
            let m = s.metrics
            let passed = s.passed.map { $0 ? "yes" : "no" } ?? ""
            let fields: [String] = [
                iso.string(from: s.date), s.kind.label, s.title,
                String(format: "%.1f", m.duration), String(format: "%.1f", m.grossWPM), String(format: "%.1f", m.netWPM),
                String(format: "%.1f", m.accuracy), "\(m.errors)", "\(m.uncorrectedErrors)", "\(m.backspaces)",
                "\(m.keystrokes)", m.rhythm.label, passed,
            ]
            lines.append(fields.map(escape).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func escape(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
