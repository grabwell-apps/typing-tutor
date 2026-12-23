import Foundation

/// Fingers used for touch typing, numbered left little (1) to right little (8), thumb (9).
public enum Finger: Int, Codable, CaseIterable, Sendable {
    case leftPinky = 1, leftRing, leftMiddle, leftIndex
    case rightIndex, rightMiddle, rightRing, rightPinky
    case thumb

    public var isLeftHand: Bool { rawValue <= 4 }

    public var kind: FingerKind {
        switch self {
        case .leftIndex, .rightIndex: return .index
        case .leftMiddle, .rightMiddle: return .middle
        case .leftRing, .rightRing: return .ring
        case .leftPinky, .rightPinky: return .pinky
        case .thumb: return .thumb
        }
    }

    /// "Use your left index finger." as one whole sentence per finger, for translation.
    public var useSentence: String {
        switch self {
        case .thumb: return String(localized: "Use your right thumb.")
        default:
            switch (isLeftHand, kind) {
            case (true, .index): return String(localized: "Use your left index finger.")
            case (true, .middle): return String(localized: "Use your left middle finger.")
            case (true, .ring): return String(localized: "Use your left ring finger.")
            case (true, _): return String(localized: "Use your left little finger.")
            case (false, .index): return String(localized: "Use your right index finger.")
            case (false, .middle): return String(localized: "Use your right middle finger.")
            case (false, .ring): return String(localized: "Use your right ring finger.")
            case (false, _): return String(localized: "Use your right little finger.")
            }
        }
    }

    public var displayName: String {
        switch self {
        case .thumb: return String(localized: "Thumb")
        default:
            // Whole phrases, so each language can order the words its own way.
            switch (isLeftHand, kind) {
            case (true, .index): return String(localized: "Left index finger")
            case (true, .middle): return String(localized: "Left middle finger")
            case (true, .ring): return String(localized: "Left ring finger")
            case (true, _): return String(localized: "Left little finger")
            case (false, .index): return String(localized: "Right index finger")
            case (false, .middle): return String(localized: "Right middle finger")
            case (false, .ring): return String(localized: "Right ring finger")
            case (false, _): return String(localized: "Right little finger")
            }
        }
    }
}

/// Finger kinds in the order used for colour slots: physically adjacent fingers get adjacent slots.
public enum FingerKind: Int, CaseIterable, Sendable {
    case index, middle, ring, pinky, thumb

    public var displayName: String {
        switch self {
        case .index: return String(localized: "Index")
        case .middle: return String(localized: "Middle")
        case .ring: return String(localized: "Ring")
        case .pinky: return String(localized: "Little")
        case .thumb: return String(localized: "Thumb")
        }
    }
}

public enum KeyRole: Hashable, Sendable {
    case character
    case tab, capsLock, returnKey, delete, leftShift, rightShift, space
    case label(String)
}

/// One key on a physical keyboard, identified by its macOS virtual key code.
public struct PhysicalKey: Identifiable, Hashable, Sendable {
    public let id: String
    public let keyCode: UInt16?
    public let width: Double // in key units; a full row is 15 units wide
    public let finger: Finger
    public let role: KeyRole
    public let isHomeRow: Bool
    public let hasBump: Bool

    init(_ id: String, _ keyCode: UInt16?, width: Double = 1, finger: Finger, role: KeyRole = .character,
         home: Bool = false, bump: Bool = false) {
        self.id = id
        self.keyCode = keyCode
        self.width = width
        self.finger = finger
        self.role = role
        self.isHomeRow = home
        self.hasBump = bump
    }
}

public enum PhysicalKeyboard {
    public static let unitsPerRow: Double = 15

    public static let ansiRows: [[PhysicalKey]] = [
        [
            PhysicalKey("grave", 50, finger: .leftPinky),
            PhysicalKey("1", 18, finger: .leftPinky),
            PhysicalKey("2", 19, finger: .leftRing),
            PhysicalKey("3", 20, finger: .leftMiddle),
            PhysicalKey("4", 21, finger: .leftIndex),
            PhysicalKey("5", 23, finger: .leftIndex),
            PhysicalKey("6", 22, finger: .rightIndex),
            PhysicalKey("7", 26, finger: .rightIndex),
            PhysicalKey("8", 28, finger: .rightMiddle),
            PhysicalKey("9", 25, finger: .rightRing),
            PhysicalKey("0", 29, finger: .rightPinky),
            PhysicalKey("minus", 27, finger: .rightPinky),
            PhysicalKey("equal", 24, finger: .rightPinky),
            PhysicalKey("delete", 51, width: 2, finger: .rightPinky, role: .delete),
        ],
        [
            PhysicalKey("tab", 48, width: 1.5, finger: .leftPinky, role: .tab),
            PhysicalKey("q", 12, finger: .leftPinky),
            PhysicalKey("w", 13, finger: .leftRing),
            PhysicalKey("e", 14, finger: .leftMiddle),
            PhysicalKey("r", 15, finger: .leftIndex),
            PhysicalKey("t", 17, finger: .leftIndex),
            PhysicalKey("y", 16, finger: .rightIndex),
            PhysicalKey("u", 32, finger: .rightIndex),
            PhysicalKey("i", 34, finger: .rightMiddle),
            PhysicalKey("o", 31, finger: .rightRing),
            PhysicalKey("p", 35, finger: .rightPinky),
            PhysicalKey("lbracket", 33, finger: .rightPinky),
            PhysicalKey("rbracket", 30, finger: .rightPinky),
            PhysicalKey("backslash", 42, width: 1.5, finger: .rightPinky),
        ],
        [
            PhysicalKey("caps", 57, width: 1.75, finger: .leftPinky, role: .capsLock),
            PhysicalKey("a", 0, finger: .leftPinky, home: true),
            PhysicalKey("s", 1, finger: .leftRing, home: true),
            PhysicalKey("d", 2, finger: .leftMiddle, home: true),
            PhysicalKey("f", 3, finger: .leftIndex, home: true, bump: true),
            PhysicalKey("g", 5, finger: .leftIndex),
            PhysicalKey("h", 4, finger: .rightIndex),
            PhysicalKey("j", 38, finger: .rightIndex, home: true, bump: true),
            PhysicalKey("k", 40, finger: .rightMiddle, home: true),
            PhysicalKey("l", 37, finger: .rightRing, home: true),
            PhysicalKey("semicolon", 41, finger: .rightPinky, home: true),
            PhysicalKey("quote", 39, finger: .rightPinky),
            PhysicalKey("return", 36, width: 2.25, finger: .rightPinky, role: .returnKey),
        ],
        [
            PhysicalKey("lshift", 56, width: 2.25, finger: .leftPinky, role: .leftShift),
            PhysicalKey("z", 6, finger: .leftPinky),
            PhysicalKey("x", 7, finger: .leftRing),
            PhysicalKey("c", 8, finger: .leftMiddle),
            PhysicalKey("v", 9, finger: .leftIndex),
            PhysicalKey("b", 11, finger: .leftIndex),
            PhysicalKey("n", 45, finger: .rightIndex),
            PhysicalKey("m", 46, finger: .rightIndex),
            PhysicalKey("comma", 43, finger: .rightMiddle),
            PhysicalKey("period", 47, finger: .rightRing),
            PhysicalKey("slash", 44, finger: .rightPinky),
            PhysicalKey("rshift", 60, width: 2.75, finger: .rightPinky, role: .rightShift),
        ],
        [
            PhysicalKey("control", nil, width: 1.25, finger: .leftPinky, role: .label("control")),
            PhysicalKey("option", PhysicalKeyboard.leftOptionCode, width: 1.25, finger: .leftPinky, role: .label("option")),
            PhysicalKey("lcommand", nil, width: 1.5, finger: .thumb, role: .label("command")),
            PhysicalKey("space", 49, width: 6, finger: .thumb, role: .space),
            PhysicalKey("rcommand", nil, width: 1.5, finger: .thumb, role: .label("command")),
            PhysicalKey("roption", PhysicalKeyboard.rightOptionCode, width: 1.25, finger: .rightPinky, role: .label("option")),
            PhysicalKey("arrows", nil, width: 2.25, finger: .rightPinky, role: .label("")),
        ],
    ]

    /// Every key on any supported shape: ANSI first, so shared key codes resolve to their ANSI entries.
    public static let allKeys: [PhysicalKey] = ansiRows.flatMap { $0 } + KeyboardShape.extraKeys
    public static let characterKeys: [PhysicalKey] = allKeys.filter { $0.role == .character }

    private static let byCode: [UInt16: PhysicalKey] = {
        var map: [UInt16: PhysicalKey] = [:]
        for key in allKeys { if let code = key.keyCode { map[code] = key } }
        return map
    }()

    public static func key(forCode code: UInt16) -> PhysicalKey? { byCode[code] }

    public static let leftShiftCode: UInt16 = 56
    public static let rightShiftCode: UInt16 = 60
    public static let spaceCode: UInt16 = 49
    public static let returnCode: UInt16 = 36
    public static let leftOptionCode: UInt16 = 58
    public static let rightOptionCode: UInt16 = 61
}
