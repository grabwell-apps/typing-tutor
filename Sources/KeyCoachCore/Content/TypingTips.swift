import Foundation

/// Short advice on how to type well, shown with lessons: posture, eyes on the screen, accuracy before speed.
public struct TypingTip: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let body: String
    /// SF Symbol name.
    public let symbol: String
}

public enum TypingTips {
    public static let posture = TypingTip(
        id: "posture", title: String(localized: "Sit comfortably"),
        body: String(localized: "Feet flat on the floor, back upright, elbows loose at your sides. Keep your wrists just above the keyboard, not resting on the desk while you type."),
        symbol: "figure.seated.side")
    public static let homeRow = TypingTip(
        id: "homeRow", title: String(localized: "Find the home row by feel"),
        body: String(localized: "Your fingers rest on the home row. The small bumps on F and J let your index fingers find their place without looking down."),
        symbol: "hand.point.up.left")
    public static let eyes = TypingTip(
        id: "eyes", title: String(localized: "Keep your eyes on the screen"),
        body: String(localized: "Looking down feels faster today and holds you back later. When you can't find a key, look at the keyboard on the screen instead."),
        symbol: "eye")
    public static let accuracy = TypingTip(
        id: "accuracy", title: String(localized: "Accuracy first"),
        body: String(localized: "Speed grows out of accurate typing. If you make many mistakes, slow down until they are rare, then let the speed come back by itself."),
        symbol: "scope")
    public static let returnHome = TypingTip(
        id: "returnHome", title: String(localized: "Come back home"),
        body: String(localized: "After each reach, bring the finger back to its home key. Every reach then starts from the same place, and your fingers learn the distances."),
        symbol: "arrow.uturn.backward")
    public static let lightTouch = TypingTip(
        id: "lightTouch", title: String(localized: "A light touch"),
        body: String(localized: "Press each key lightly and let it go at once. Hammering the keys tires your hands and doesn't make you faster."),
        symbol: "hand.tap")
    public static let rightFinger = TypingTip(
        id: "rightFinger", title: String(localized: "The right finger, every time"),
        body: String(localized: "Use the finger the lesson shows, even when another one seems quicker now. The habit pays off once every key has its own finger."),
        symbol: "hand.raised.fingers.spread")
    public static let shift = TypingTip(
        id: "shift", title: String(localized: "Shift with the other hand"),
        body: String(localized: "For a capital, hold Shift with the little finger of the other hand, press the letter, then let go of both."),
        symbol: "shift")
    public static let rhythm = TypingTip(
        id: "rhythm", title: String(localized: "An even rhythm"),
        body: String(localized: "Steady keystrokes beat quick bursts and pauses. Type at a pace you can keep through the whole line."),
        symbol: "metronome")
    public static let thumbs = TypingTip(
        id: "thumbs", title: String(localized: "Space with your thumb"),
        body: String(localized: "Tap the space bar with the side of your thumb, without lifting your other fingers from the home row."),
        symbol: "space")
    public static let breaks = TypingTip(
        id: "breaks", title: String(localized: "Take short breaks"),
        body: String(localized: "Every 20 to 30 minutes, stand up, look into the distance and stretch your fingers and shoulders."),
        symbol: "cup.and.saucer")
    public static let often = TypingTip(
        id: "often", title: String(localized: "Little and often"),
        body: String(localized: "Fifteen minutes a day does more than an hour once a week. Your hands keep what they practise regularly."),
        symbol: "calendar")
    public static let words = TypingTip(
        id: "words", title: String(localized: "Think in words"),
        body: String(localized: "As you get faster, read a whole word ahead and type it as one movement, not letter by letter."),
        symbol: "text.word.spacing")
    public static let reach = TypingTip(
        id: "reach", title: String(localized: "Reach, don't move your hand"),
        body: String(localized: "For keys away from the home row, stretch the one finger and keep the others close to their home keys."),
        symbol: "arrow.up.and.down.and.arrow.left.and.right")

    public static let keypadHome = TypingTip(
        id: "keypadHome", title: String(localized: "Find 5 by feel"),
        body: String(localized: "On the number pad, the bump on 5 is your home key. Rest the index, middle and ring fingers on 4 5 6, and the thumb on 0."),
        symbol: "number.square")

    /// Every tip, in the order the touch course meets them.
    public static let all: [TypingTip] = [posture, homeRow, eyes, accuracy, returnHome, lightTouch, rightFinger, reach,
                                          shift, rhythm, thumbs, breaks, often, words, keypadHome]

    /// The points shown before a learner's very first lesson.
    public static let gettingReady: [TypingTip] = [posture, homeRow, eyes, accuracy]

    /// The tip shown with a lesson.
    public static func tip(course: CourseID, lesson index: Int) -> TypingTip {
        let order: [TypingTip]
        switch course {
        case .touch, .junior:
            // Lesson by lesson, matching what each lesson asks of the hands.
            // Lesson 1 already opens with posture, home row, eyes and accuracy (`gettingReady`).
            order = [thumbs, returnHome, reach, rightFinger, lightTouch, eyes, accuracy, breaks, often, shift,
                     reach, returnHome, rhythm]
        case .speed, .boost: order = [rhythm, words, accuracy, breaks, lightTouch, often]
        case .reading: order = [words, rhythm, eyes, accuracy, breaks, often]
        case .symbols, .accents: order = [reach, returnHome, eyes, accuracy, shift, rhythm, often]
        case .numpad: order = [keypadHome, returnHome, eyes, accuracy, rhythm]
        }
        return order[index % order.count]
    }
}
