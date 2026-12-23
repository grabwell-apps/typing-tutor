import Carbon
import Foundation

extension Character {
    /// A combining mark that ordinary spelling needs: Indic vowel signs and virama, Thai vowels and tone marks.
    /// Not the vowel marks of Arabic, Hebrew and related scripts, which everyday text leaves out, nor Latin
    /// combining accents.
    public var isSpelledMark: Bool {
        guard unicodeScalars.count == 1, let scalar = unicodeScalars.first else { return false }
        switch scalar.properties.generalCategory {
        case .nonspacingMark, .spacingMark, .enclosingMark: break
        default: return false
        }
        return !(0x0300..<0x0370).contains(scalar.value) && !(0x0590..<0x0900).contains(scalar.value)
            && !(0xFB1D..<0xFE00).contains(scalar.value)
    }
}

public struct KeyCaps: Hashable, Sendable {
    public var base: String
    public var shifted: String
    public init(base: String, shifted: String) {
        self.base = base
        self.shifted = shifted
    }
}

/// One key press: a physical key, with or without Shift and Option.
public struct KeyStroke: Hashable, Sendable {
    public let code: UInt16
    public let shift: Bool
    public let option: Bool
    public init(code: UInt16, shift: Bool = false, option: Bool = false) {
        self.code = code
        self.shift = shift
        self.option = option
    }
}

/// Maps physical keys to the characters they produce in the user's keyboard layout.
public struct KeyboardLayoutMap: Sendable {
    public let name: String
    /// The macOS input source ID, e.g. "com.apple.keylayout.US". Empty for the built-in fallback.
    public let id: String
    public let caps: [UInt16: KeyCaps]
    /// What each numeric-keypad key types, by key code.
    public let keypad: [UInt16: String]
    /// Accent (dead) keys: pressing one types nothing until the next key, e.g. ´ then a = á.
    public let deadKeys: Set<KeyStroke>
    /// Characters that take Option, or an accent key and then a second key.
    private let sequences: [Character: [KeyStroke]]
    /// Accent keys whose own mark is part of ordinary spelling (the Devanagari virama ्): the mark joins the next
    /// letter, so the key is taught and hinted like any other.
    private let deadMarks: [KeyStroke: Character]
    private let reverse: [Character: (code: UInt16, shift: Bool)]
    private let keypadReverse: [Character: UInt16]

    public init(name: String, caps: [UInt16: KeyCaps], id: String = "",
                keypad: [UInt16: String] = NumericKeypad.defaultCharacters,
                deadKeys: Set<KeyStroke> = [], sequences: [Character: [KeyStroke]] = [:],
                deadKeyOutputs: [KeyStroke: Character] = [:]) {
        self.name = name
        self.id = id
        let deadMarks = deadKeyOutputs.filter { deadKeys.contains($0.key) && $0.value.isSpelledMark }
        self.deadMarks = deadMarks
        var caps = caps
        for (stroke, mark) in deadMarks {
            guard var cap = caps[stroke.code] else { continue }
            if stroke.shift, cap.shifted.isEmpty { cap.shifted = String(mark) }
            if !stroke.shift, cap.base.isEmpty { cap.base = String(mark) }
            caps[stroke.code] = cap
        }
        self.caps = caps
        self.keypad = keypad
        self.deadKeys = deadKeys
        var keypadReverse: [Character: UInt16] = [:]
        for key in NumericKeypad.characterKeys {
            if let s = keypad[key.keyCode], s.count == 1, let c = s.first, keypadReverse[c] == nil { keypadReverse[c] = key.keyCode }
        }
        self.keypadReverse = keypadReverse
        var reverse: [Character: (code: UInt16, shift: Bool)] = [:]
        // Visit keys in a stable order so duplicates resolve deterministically. Accent keys type nothing on
        // their own, so they don't count as typing their glyph.
        for key in PhysicalKeyboard.characterKeys {
            guard let code = key.keyCode, let cap = caps[code] else { continue }
            if let c = cap.base.first, cap.base.count == 1, reverse[c] == nil,
               !deadKeys.contains(KeyStroke(code: code)) { reverse[c] = (code, false) }
            if let c = cap.shifted.first, cap.shifted.count == 1, reverse[c] == nil,
               !deadKeys.contains(KeyStroke(code: code, shift: true)) { reverse[c] = (code, true) }
        }
        for (stroke, mark) in deadMarks.sorted(by: { ($0.key.code, $0.key.shift ? 1 : 0) < ($1.key.code, $1.key.shift ? 1 : 0) })
            where reverse[mark] == nil { reverse[mark] = (stroke.code, stroke.shift) }
        reverse[" "] = (PhysicalKeyboard.spaceCode, false)
        reverse["\n"] = (PhysicalKeyboard.returnCode, false)
        self.reverse = reverse
        self.sequences = sequences.filter { reverse[$0.key] == nil }
    }

    /// The key presses that type `character`: one for a plain or shifted key; Option, or an accent key
    /// followed by a second key, for the rest. Nil if the layout can't type it.
    public func strokes(for character: Character) -> [KeyStroke]? {
        if let loc = reverse[character] { return [KeyStroke(code: loc.code, shift: loc.shift)] }
        return sequences[character]
    }

    /// True if the layout can type `character` in any way.
    public func canType(_ character: Character) -> Bool { strokes(for: character) != nil }

    /// Characters typed with Option or an accent key, e.g. "á" on a Spanish layout.
    public var composedCharacters: [Character] { sequences.keys.sorted() }

    /// How a key press is written in instructions: "a", "⇧ ¨", "⌥ e".
    public func label(for stroke: KeyStroke) -> String {
        let cap = caps[stroke.code]
        if stroke.code == PhysicalKeyboard.spaceCode { return String(localized: "Space") }
        if stroke.option {
            return "⌥ " + (stroke.shift ? "⇧ " : "") + (cap?.base.uppercased() ?? "")
        }
        if stroke.shift { return cap?.shifted ?? "" }
        return cap?.base ?? ""
    }

    /// Which key (and whether Shift) produces `character`.
    public func location(of character: Character) -> (code: UInt16, shift: Bool)? {
        reverse[character]
    }

    /// Which numeric-keypad key types `character`.
    public func keypadCode(of character: Character) -> UInt16? {
        keypadReverse[character]
    }

    public func keypadCharacter(code: UInt16) -> Character? {
        guard let s = keypad[code], s.count == 1 else { return nil }
        return s.first
    }

    /// What one press of the key types. Nil for accent keys, which type nothing on their own.
    public func character(code: UInt16, shifted: Bool) -> Character? {
        if let mark = deadMarks[KeyStroke(code: code, shift: shifted)] { return mark }
        guard let cap = caps[code], !deadKeys.contains(KeyStroke(code: code, shift: shifted)) else { return nil }
        let s = shifted ? cap.shifted : cap.base
        return s.count == 1 ? s.first : nil
    }

    /// Shift key to hold for `character`: the one on the opposite hand from the typing finger.
    public func shiftKeyCode(for character: Character) -> UInt16? {
        guard let loc = location(of: character), loc.shift, let key = PhysicalKeyboard.key(forCode: loc.code) else {
            return nil
        }
        return key.finger.isLeftHand ? PhysicalKeyboard.rightShiftCode : PhysicalKeyboard.leftShiftCode
    }

    // MARK: - Built-in fallback

    public static let usQWERTY: KeyboardLayoutMap = {
        let pairs: [(UInt16, String, String)] = [
            (50, "`", "~"), (18, "1", "!"), (19, "2", "@"), (20, "3", "#"), (21, "4", "$"), (23, "5", "%"),
            (22, "6", "^"), (26, "7", "&"), (28, "8", "*"), (25, "9", "("), (29, "0", ")"), (27, "-", "_"),
            (24, "=", "+"),
            (12, "q", "Q"), (13, "w", "W"), (14, "e", "E"), (15, "r", "R"), (17, "t", "T"), (16, "y", "Y"),
            (32, "u", "U"), (34, "i", "I"), (31, "o", "O"), (35, "p", "P"), (33, "[", "{"), (30, "]", "}"),
            (42, "\\", "|"),
            (0, "a", "A"), (1, "s", "S"), (2, "d", "D"), (3, "f", "F"), (5, "g", "G"), (4, "h", "H"),
            (38, "j", "J"), (40, "k", "K"), (37, "l", "L"), (41, ";", ":"), (39, "'", "\""),
            (6, "z", "Z"), (7, "x", "X"), (8, "c", "C"), (9, "v", "V"), (11, "b", "B"), (45, "n", "N"),
            (46, "m", "M"), (43, ",", "<"), (47, ".", ">"), (44, "/", "?"),
        ]
        var caps: [UInt16: KeyCaps] = [:]
        for (code, base, shifted) in pairs { caps[code] = KeyCaps(base: base, shifted: shifted) }
        return KeyboardLayoutMap(name: "U.S.", caps: caps, id: "com.apple.keylayout.US")
    }()

    // MARK: - Current macOS layout

    /// Reads the active keyboard layout via Text Input Sources. Call on the main thread.
    public static func current() -> KeyboardLayoutMap {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue() else { return .usQWERTY }
        return map(for: source)
    }

    /// An installed keyboard layout by input source ID (enabled or not), e.g. "com.apple.keylayout.Spanish-ISO".
    public static func installed(id inputSourceID: String) -> KeyboardLayoutMap? {
        let filter = [kTISPropertyInputSourceID as String: inputSourceID] as CFDictionary
        guard let list = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource],
              let source = list.first else { return nil }
        return map(for: source)
    }

    static func map(for source: TISInputSource) -> KeyboardLayoutMap {
        var name = "Keyboard"
        var id = ""
        if let p = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) {
            id = Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
        }
        if let p = TISGetInputSourceProperty(source, kTISPropertyLocalizedName) {
            name = Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
        }
        guard let dataPtr = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return KeyboardLayoutMap(name: name, caps: usQWERTY.caps, id: id)
        }
        let data = Unmanaged<CFData>.fromOpaque(dataPtr).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(data) else { return KeyboardLayoutMap(name: name, caps: usQWERTY.caps, id: id) }

        var caps: [UInt16: KeyCaps] = [:]
        var keypad: [UInt16: String] = [:]
        var deadKeys: Set<KeyStroke> = []
        var sequences: [Character: [KeyStroke]] = [:]
        var deadOutputs: [KeyStroke: Character] = [:]
        bytes.withMemoryRebound(to: UCKeyboardLayout.self, capacity: 1) { layout in
            for key in PhysicalKeyboard.characterKeys {
                guard let code = key.keyCode else { continue }
                caps[code] = KeyCaps(base: translate(layout, code, 0), shifted: translate(layout, code, modifiers(shift: true)))
            }
            for key in NumericKeypad.characterKeys {
                let s = translate(layout, key.keyCode, 0)
                keypad[key.keyCode] = s.isEmpty ? NumericKeypad.defaultCharacters[key.keyCode] : s
            }
            (deadKeys, sequences, deadOutputs) = composedStrokes(layout)
        }
        return KeyboardLayoutMap(name: name, caps: caps, id: id, keypad: keypad, deadKeys: deadKeys, sequences: sequences,
                                 deadKeyOutputs: deadOutputs)
    }

    private static func modifiers(shift: Bool = false, option: Bool = false) -> UInt32 {
        (shift ? UInt32((shiftKey >> 8) & 0xFF) : 0) | (option ? UInt32((optionKey >> 8) & 0xFF) : 0)
    }

    /// Finds the accent keys, and every character typed with Option or with an accent key then a second key.
    /// A way without Option wins (on French AZERTY ê is ^ then e, as typists learn it, not the Option-E shortcut);
    /// otherwise the shorter way: one Option press over two presses.
    private static func composedStrokes(_ layout: UnsafePointer<UCKeyboardLayout>)
        -> (dead: Set<KeyStroke>, sequences: [Character: [KeyStroke]], outputs: [KeyStroke: Character]) {
        let codes = PhysicalKeyboard.characterKeys.compactMap(\.keyCode)
        let plain = codes.flatMap { [KeyStroke(code: $0), KeyStroke(code: $0, shift: true)] }
        let optioned = codes.flatMap { [KeyStroke(code: $0, option: true), KeyStroke(code: $0, shift: true, option: true)] }
        var dead: [(KeyStroke, UInt32)] = []
        var sequences: [Character: [KeyStroke]] = [:]
        func cost(_ strokes: [KeyStroke]) -> (Int, Int) { (strokes.contains(where: \.option) ? 1 : 0, strokes.count) }
        func add(_ s: String, _ strokes: [KeyStroke]) {
            guard s.count == 1, let c = s.first, let scalar = c.unicodeScalars.first, scalar.value >= 32, scalar.value != 127,
                  sequences[c].map({ cost($0) > cost(strokes) }) ?? true else { return }
            sequences[c] = strokes
        }
        for stroke in plain + optioned {
            var state: UInt32 = 0
            let out = press(layout, stroke, state: &state)
            if out.isEmpty && state != 0 {
                dead.append((stroke, state))
            } else if stroke.option {
                add(out, [stroke])
            }
        }
        // What each accent key types before a space: its accent (´), or on Devanagari the virama ् followed by the space.
        var outputs: [KeyStroke: Character] = [:]
        for (deadStroke, state) in dead {
            var s = state
            if let first = press(layout, KeyStroke(code: PhysicalKeyboard.spaceCode), state: &s).first { outputs[deadStroke] = first }
            for second in plain + [KeyStroke(code: PhysicalKeyboard.spaceCode)] {
                var s = state
                add(press(layout, second, state: &s), [deadStroke, second])
            }
        }
        return (Set(dead.map(\.0)), sequences, outputs)
    }

    private static func press(_ layout: UnsafePointer<UCKeyboardLayout>, _ stroke: KeyStroke, state: inout UInt32) -> String {
        var length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let status = UCKeyTranslate(layout, stroke.code, UInt16(kUCKeyActionDown),
                                    modifiers(shift: stroke.shift, option: stroke.option), UInt32(LMGetKbdType()),
                                    0, &state, 4, &length, &chars)
        guard status == noErr, length > 0 else { return "" }
        return String(utf16CodeUnits: chars, count: length)
    }

    /// True if every letter a–z is on an unshifted key. The word and sentence drills need this.
    public var hasLatinLetters: Bool {
        let bases = Set(caps.values.compactMap { $0.base.count == 1 ? $0.base.first : nil })
        return "abcdefghijklmnopqrstuvwxyz".allSatisfy { bases.contains($0) }
    }

    /// Makes the keyboard layout with this input source ID the active one. Returns false if it isn't enabled.
    @discardableResult
    /// Switches the Mac to a layout, first adding it to the input menu if it isn't there yet (the person asked
    /// for this layout by pressing the switch button).
    public static func select(inputSourceID: String) -> Bool {
        let filter = [kTISPropertyInputSourceID as String: inputSourceID] as CFDictionary
        if let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource], let source = list.first {
            return TISSelectInputSource(source) == noErr
        }
        guard let all = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource],
              let source = all.first, TISEnableInputSource(source) == noErr else { return false }
        return TISSelectInputSource(source) == noErr
    }

    private static func translate(_ layout: UnsafePointer<UCKeyboardLayout>, _ code: UInt16, _ modifiers: UInt32) -> String {
        var deadKeyState: UInt32 = 0
        var length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let status = UCKeyTranslate(layout, code, UInt16(kUCKeyActionDisplay), modifiers, UInt32(LMGetKbdType()),
                                    OptionBits(1 << kUCKeyTranslateNoDeadKeysBit), &deadKeyState, 4, &length, &chars)
        guard status == noErr, length > 0 else { return "" }
        let s = String(utf16CodeUnits: chars, count: length)
        if let scalar = s.unicodeScalars.first, scalar.value < 32 || scalar.value == 127 { return "" }
        return s
    }
}
