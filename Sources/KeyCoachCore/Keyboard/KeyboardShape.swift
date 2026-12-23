import Carbon
import Foundation

/// The physical shape of a Mac keyboard. ISO (UK and most of Europe) adds a key next to the left Shift
/// and has a tall Return key; JIS (Japan) adds ¥ and _ keys and input-mode keys around the space bar.
public enum KeyboardShape: String, CaseIterable, Codable, Sendable {
    case ansi, iso, jis

    public var displayName: String {
        switch self {
        case .ansi: return String(localized: "ANSI (US)")
        case .iso: return String(localized: "ISO (UK / Europe)")
        case .jis: return String(localized: "JIS (Japan)")
        }
    }

    /// The shape macOS reports for the keyboard in use.
    public static func detected() -> KeyboardShape {
        switch KBGetLayoutType(Int16(LMGetKbdType())) {
        case OSType(kKeyboardISO): return .iso
        case OSType(kKeyboardJIS): return .jis
        default: return .ansi
        }
    }

    /// Keys that exist only on ISO or JIS keyboards. Their characters are read from the layout too.
    static let extraKeys: [PhysicalKey] = [
        PhysicalKey("iso-section", 10, finger: .leftPinky),
        PhysicalKey("jis-yen", 93, finger: .rightPinky),
        PhysicalKey("jis-underscore", 94, finger: .rightPinky),
    ]

    public var rows: [[PhysicalKey]] {
        switch self {
        case .ansi: return PhysicalKeyboard.ansiRows
        case .iso: return Self.isoRows
        case .jis: return Self.jisRows
        }
    }

    private static func ansiRow(_ index: Int) -> [PhysicalKey] { PhysicalKeyboard.ansiRows[index] }
    private static func key(_ id: String) -> PhysicalKey {
        PhysicalKeyboard.ansiRows.flatMap { $0 }.first { $0.id == id }!
    }
    private static func keys(_ ids: [String]) -> [PhysicalKey] { ids.map(key) }

    private static let letterRowTop = keys(["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"])
    private static let letterRowHome = keys(["a", "s", "d", "f", "g", "h", "j", "k", "l", "semicolon"])
    private static let letterRowBottom = keys(["z", "x", "c", "v", "b", "n", "m", "comma", "period", "slash"])
    private static let numbers = keys(["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"])
    private static let modifierRow = ansiRow(4)

    /// Apple ISO: § left of 1, ` between a short left Shift and Z, \ left of an L-shaped Return.
    static let isoRows: [[PhysicalKey]] = [
        [PhysicalKey("iso-section", 10, finger: .leftPinky)] + numbers + keys(["minus", "equal"])
            + [PhysicalKey("delete", 51, width: 2, finger: .rightPinky, role: .delete)],
        [PhysicalKey("tab", 48, width: 1.5, finger: .leftPinky, role: .tab)] + letterRowTop + keys(["lbracket", "rbracket"])
            + [PhysicalKey("return-top", 36, width: 1.5, finger: .rightPinky, role: .returnKey)],
        [PhysicalKey("caps", 57, width: 1.75, finger: .leftPinky, role: .capsLock)] + letterRowHome
            + [key("quote"), PhysicalKey("backslash", 42, finger: .rightPinky),
               PhysicalKey("return", 36, width: 1.25, finger: .rightPinky, role: .returnKey)],
        [PhysicalKey("lshift", 56, width: 1.25, finger: .leftPinky, role: .leftShift), key("grave")] + letterRowBottom
            + [PhysicalKey("rshift", 60, width: 2.75, finger: .rightPinky, role: .rightShift)],
        modifierRow,
    ]

    /// Apple JIS: ¥ after ^, @ [ on the top row, : ] on the home row, _ before right Shift,
    /// and the 英数 / かな keys beside the space bar.
    static let jisRows: [[PhysicalKey]] = [
        numbers + keys(["minus", "equal"])
            + [PhysicalKey("jis-yen", 93, finger: .rightPinky),
               PhysicalKey("delete", 51, width: 2, finger: .rightPinky, role: .delete)],
        [PhysicalKey("tab", 48, width: 1.5, finger: .leftPinky, role: .tab)] + letterRowTop + keys(["lbracket", "rbracket"])
            + [PhysicalKey("return-top", 36, width: 1.5, finger: .rightPinky, role: .returnKey)],
        [PhysicalKey("caps", 57, width: 1.75, finger: .leftPinky, role: .capsLock)] + letterRowHome
            + [key("quote"), PhysicalKey("backslash", 42, finger: .rightPinky),
               PhysicalKey("return", 36, width: 1.25, finger: .rightPinky, role: .returnKey)],
        [PhysicalKey("lshift", 56, width: 2.25, finger: .leftPinky, role: .leftShift)] + letterRowBottom
            + [PhysicalKey("jis-underscore", 94, finger: .rightPinky),
               PhysicalKey("rshift", 60, width: 1.75, finger: .rightPinky, role: .rightShift)],
        [
            PhysicalKey("option", PhysicalKeyboard.leftOptionCode, width: 1.25, finger: .leftPinky, role: .label("option")),
            PhysicalKey("lcommand", nil, width: 1.5, finger: .thumb, role: .label("command")),
            PhysicalKey("eisu", nil, width: 1.25, finger: .thumb, role: .label("英数")),
            PhysicalKey("space", 49, width: 5, finger: .thumb, role: .space),
            PhysicalKey("kana", nil, width: 1.25, finger: .thumb, role: .label("かな")),
            PhysicalKey("rcommand", nil, width: 1.5, finger: .thumb, role: .label("command")),
            PhysicalKey("arrows", nil, width: 3.25, finger: .rightPinky, role: .label("")),
        ],
    ]
}
