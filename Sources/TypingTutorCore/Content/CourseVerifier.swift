import Foundation

/// A drill or check that uses characters its lesson hasn't introduced yet.
public struct CourseKeyProblem: Hashable, Identifiable, Sendable {
    public var id: String { "\(lesson).\(step)" }
    public let lesson: Int
    public let lessonTitle: String
    public let step: Int
    public let stepTitle: String
    /// The characters not introduced in this lesson or before, in the order they first appear.
    public let stray: [Character]
}

/// "Check keys": every key drill, text drill and lesson check may only use keys introduced in its lesson or the
/// lessons before it.
///
/// Always allowed: Space and Return. Also allowed, because they only add Shift (or Option, or an accent key) to keys
/// already learned:
/// - capitals of introduced letters ("F" once "f" is introduced), on any keyboard;
/// - with the course's keyboard known, any character typed only with introduced keys: ":" once ";" is introduced on
///   a U.S. keyboard, "é" once "´" and "e" are introduced on a keyboard with an accent key.
/// Key introductions introduce keys; instruction pages type nothing. Neither is checked.
public enum CourseVerifier {
    /// Problems in lesson order. `layout` is the course's keyboard; nil for "Any keyboard".
    public static func checkKeys(_ course: CustomCourse, layout: KeyboardLayoutMap? = nil) -> [CourseKeyProblem] {
        var problems: [CourseKeyProblem] = []
        for (i, lesson) in course.lessons.enumerated() {
            let known = Set(course.introducedKeys(through: i).flatMap { units(String($0)) })
            for (j, step) in lesson.steps.enumerated() {
                let typed: String
                switch step.kind {
                case .instructions, .keyIntro: continue
                case .keyDrill: typed = step.keys
                case .textDrill, .check: typed = CustomLesson.normalised(step.text)
                }
                var seen = Set<Character>()
                let stray = units(typed).filter { !isAllowed($0, known: known, layout: layout) && seen.insert($0).inserted }
                if !stray.isEmpty {
                    problems.append(CourseKeyProblem(lesson: i, lessonTitle: lesson.title, step: j,
                                                     stepTitle: step.displayTitle, stray: stray))
                }
            }
        }
        return problems
    }

    /// True when some lesson introduces keys. Without any, every drill would be a problem, so the editor says so
    /// instead of listing them.
    public static func introducesKeys(_ course: CustomCourse) -> Bool {
        course.lessons.indices.contains { !course.lessonKeys($0).isEmpty }
    }

    /// Whether `c` can be typed with the introduced keys (`known`).
    public static func isAllowed(_ c: Character, known: Set<Character>, layout: KeyboardLayoutMap?) -> Bool {
        if c == " " || c == "\n" || known.contains(c) { return true }
        let lower = String(c).lowercased()
        if lower.count == 1, let l = lower.first, l != c, known.contains(l) { return true }
        guard let layout, let strokes = layout.strokes(for: c) else { return false }
        return strokes.allSatisfy { stroke in
            if stroke.code == PhysicalKeyboard.spaceCode { return true }
            guard let base = layout.caps[stroke.code]?.base, base.count == 1, let key = base.first else { return false }
            let lowerKey = String(key).lowercased()
            return known.contains(key) || (lowerKey.count == 1 && lowerKey.first.map { known.contains($0) } == true)
        }
    }

    /// The text as single code points (precomposed), the units keys type.
    static func units(_ text: String) -> [Character] {
        text.precomposedStringWithCanonicalMapping.unicodeScalars.map { Character($0) }
    }
}
