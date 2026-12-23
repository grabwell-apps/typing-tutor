import Foundation

/// The numeric keypad on extended Mac keyboards, with the fingers of the right hand.
/// Kept apart from the main keyboard so its digits never shadow the number row.
public enum NumericKeypad {
    /// One keypad key, placed on a 4 × 5 grid. Enter is two rows tall and 0 two columns wide.
    public struct Key: Identifiable, Hashable, Sendable {
        public let id: String
        public let keyCode: UInt16
        public let column: Int
        public let row: Int
        public let width: Int
        public let height: Int
        public let finger: Finger
        public let label: String?
        public let isHome: Bool
        public let hasBump: Bool

        init(_ id: String, _ code: UInt16, col: Int, row: Int, w: Int = 1, h: Int = 1, finger: Finger,
             label: String? = nil, home: Bool = false, bump: Bool = false) {
            self.id = id
            keyCode = code
            column = col
            self.row = row
            width = w
            height = h
            self.finger = finger
            self.label = label
            isHome = home
            hasBump = bump
        }
    }

    public static let columns = 4
    public static let rows = 5
    public static let enterCode: UInt16 = 76

    /// Index finger on 4, middle on 5 (the bump), ring on 6, little finger on + and Enter, thumb on 0.
    public static let keys: [Key] = [
        Key("clear", 71, col: 0, row: 0, finger: .rightIndex, label: "clear"),
        Key("equals", 81, col: 1, row: 0, finger: .rightMiddle),
        Key("divide", 75, col: 2, row: 0, finger: .rightRing),
        Key("multiply", 67, col: 3, row: 0, finger: .rightPinky),
        Key("7", 89, col: 0, row: 1, finger: .rightIndex),
        Key("8", 91, col: 1, row: 1, finger: .rightMiddle),
        Key("9", 92, col: 2, row: 1, finger: .rightRing),
        Key("minus", 78, col: 3, row: 1, finger: .rightPinky),
        Key("4", 86, col: 0, row: 2, finger: .rightIndex, home: true),
        Key("5", 87, col: 1, row: 2, finger: .rightMiddle, home: true, bump: true),
        Key("6", 88, col: 2, row: 2, finger: .rightRing, home: true),
        Key("plus", 69, col: 3, row: 2, finger: .rightPinky),
        Key("1", 83, col: 0, row: 3, finger: .rightIndex),
        Key("2", 84, col: 1, row: 3, finger: .rightMiddle),
        Key("3", 85, col: 2, row: 3, finger: .rightRing),
        Key("enter", 76, col: 3, row: 3, h: 2, finger: .rightPinky, label: "enter"),
        Key("0", 82, col: 0, row: 4, w: 2, finger: .thumb),
        Key("decimal", 65, col: 2, row: 4, finger: .rightRing),
    ]

    /// Keys that type a character (all but clear and Enter).
    public static let characterKeys: [Key] = keys.filter { $0.label == nil }

    /// What each key types on a U.S. layout. Some layouts put a comma on the decimal key.
    public static let defaultCharacters: [UInt16: String] = [
        82: "0", 83: "1", 84: "2", 85: "3", 86: "4", 87: "5", 88: "6", 89: "7", 91: "8", 92: "9",
        65: ".", 75: "/", 67: "*", 78: "-", 69: "+", 81: "=",
    ]

    private static let byCode: [UInt16: Key] = Dictionary(uniqueKeysWithValues: keys.map { ($0.keyCode, $0) })

    public static func key(forCode code: UInt16) -> Key? { byCode[code] }
}
