import Foundation

// MARK: - Options

/// How long a Custom Review runs: drills get more or less text, games more or less time.
public enum ReviewLength: String, CaseIterable, Identifiable, Sendable {
    case short, normal, long

    public var id: String { rawValue }

    public var factor: Double {
        switch self {
        case .short: return 0.6
        case .normal: return 1
        case .long: return 1.7
        }
    }

    public var gameSeconds: Double {
        switch self {
        case .short: return 45
        case .normal: return 60
        case .long: return 90
        }
    }

    public var title: String {
        switch self {
        case .short: return String(localized: "Short")
        case .normal: return String(localized: "Normal")
        case .long: return String(localized: "Long")
        }
    }
}

/// What a Custom Review is: a typing drill, or a Bubble Pop round with the chosen keys.
public enum ReviewExercise: String, CaseIterable, Identifiable, Sendable {
    case drill, game
    public var id: String { rawValue }
    public var title: String { self == .drill ? "Typing drill" : "Bubble Pop" }
}

// MARK: - Key ratings

/// How much trouble a key gives, from its miss rate. Keys with too few presses aren't rated.
public enum KeyRating: Int, Comparable, Sendable {
    case ok, difficult, problematic

    public static let minAttempts = 12
    public static let difficultRate = 0.06
    public static let problematicRate = 0.15

    public static func rating(for stat: KeyStat) -> KeyRating? {
        guard stat.attempts >= minAttempts else { return nil }
        if stat.missRate >= problematicRate { return .problematic }
        if stat.missRate >= difficultRate { return .difficult }
        return .ok
    }

    public var title: String {
        switch self {
        case .ok: return String(localized: "OK")
        case .difficult: return String(localized: "Difficult")
        case .problematic: return String(localized: "Problematic")
        }
    }

    public static func < (a: KeyRating, b: KeyRating) -> Bool { a.rawValue < b.rawValue }
}

// MARK: - Studied keys

extension DataStore {
    /// The furthest lesson with any completed exercise in a course, or nil if none.
    public func furthestLesson(in course: CourseID) -> Int? {
        let prefix = course == .touch ? "L" : "\(course.rawValue).L"
        return data.completedExercises.compactMap { key -> Int? in
            guard key.hasPrefix(prefix) else { return nil }
            let rest = key.dropFirst(prefix.count)
            guard let dot = rest.firstIndex(of: ".") else { return nil }
            return Int(rest[..<dot])
        }.max()
    }

    /// Every key taught up to the furthest lesson reached in the touch or junior course
    /// (they teach the same key groups), without space and Return.
    public func studiedCharacters(layout: KeyboardLayoutMap) -> [Character] {
        guard let lesson = [furthestLesson(in: .touch), furthestLesson(in: .junior)].compactMap({ $0 }).max() else { return [] }
        return Curriculum.knownCharacters(through: min(lesson, Curriculum.lessons.count - 1), layout: layout)
            .filter { !$0.isWhitespace }.sorted()
    }
}

// MARK: - Review game

public enum ReviewGame {
    /// Bubble Pop characters for reviewing keys: the keys three times over, plus the home-row keys
    /// that anchor them.
    public static func characters(focus: [Character], layout: KeyboardLayoutMap) -> [Character] {
        let home = Curriculum.lessons[0].newKeyCodes.compactMap { layout.character(code: $0, shifted: false) }
        return focus + focus + focus + home
    }
}

// MARK: - Themed words

/// Word lists by topic for Custom Review. Lower case letters only.
public enum WordTheme: String, CaseIterable, Identifiable, Sendable {
    case everyday, nature, food, sport, science, work

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .everyday: return String(localized: "Everyday words")
        case .nature: return String(localized: "Animals and nature")
        case .food: return String(localized: "Food and cooking")
        case .sport: return String(localized: "Sport and games")
        case .science: return String(localized: "Science and space")
        case .work: return String(localized: "Work and office")
        }
    }

    /// The theme's English words. Other languages: `TypingLanguage.themeWords(_:)`.
    public var words: [String] { englishWords }

    /// The theme's English words; everyday words come from the general word bank.
    var englishWords: [String] {
        switch self {
        case .everyday: return WordBank.english
        case .nature: return Self.split(Self.natureWords)
        case .food: return Self.split(Self.foodWords)
        case .sport: return Self.split(Self.sportWords)
        case .science: return Self.split(Self.scienceWords)
        case .work: return Self.split(Self.workWords)
        }
    }

    private static func split(_ raw: String) -> [String] {
        var seen = Set<String>()
        return raw.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init).filter { seen.insert($0).inserted }
    }

    private static let natureWords = """
    tree leaf forest river lake pond stream valley hill mountain meadow field flower petal seed root branch \
    bark moss fern grass reed willow oak pine maple birch cloud rain storm thunder breeze frost snow sunrise \
    sunset shore wave tide sand pebble rock cliff cave island desert jungle swamp fox wolf bear deer moose \
    otter beaver badger rabbit squirrel hedgehog mole owl hawk eagle robin sparrow swan goose duck heron \
    salmon trout whale dolphin seal crab turtle frog toad newt lizard snake beetle ant bee wasp moth \
    butterfly spider snail worm zebra giraffe lion tiger panda koala kangaroo camel yak bison
    """

    private static let foodWords = """
    bread butter cheese milk cream yogurt egg flour sugar salt pepper honey jam rice pasta noodle soup stew \
    salad sauce gravy pie cake cookie muffin pancake waffle toast porridge cereal apple pear plum peach \
    cherry grape lemon lime orange banana mango melon berry kiwi fig date carrot potato onion garlic leek \
    pea bean corn tomato pepper cucumber lettuce cabbage spinach pumpkin squash mushroom olive bake boil \
    fry grill roast stir chop slice whisk knead taste recipe kitchen oven pan pot bowl spoon fork knife \
    plate cup mug jug kettle lunch dinner supper breakfast snack picnic feast dessert juice tea coffee \
    cocoa pizza curry taco sushi dumpling
    """

    private static let sportWords = """
    ball bat goal net match team coach player captain keeper referee whistle score point serve volley \
    pass kick shoot dribble tackle sprint race relay lap track field court pitch pool swim dive surf sail \
    row paddle climb hike cycle skate ski jump throw catch run walk lift stretch train practise medal \
    trophy cup final league season fixture rival winner record champion tennis football rugby cricket \
    hockey netball golf boxing judo karate chess cards dice board puzzle quiz game level round turn win \
    lose draw cheer crowd stadium helmet gloves boots racket club stick
    """

    private static let scienceWords = """
    atom molecule cell gene protein energy force mass weight gravity motion speed light sound heat \
    magnet charge circuit battery wire current voltage lens mirror prism wave laser crystal metal iron \
    copper gold silver carbon oxygen hydrogen water vapour liquid solid gas acid salt experiment test \
    theory data graph chart measure scale ruler beaker flask microscope telescope planet star comet moon \
    orbit rocket galaxy nebula asteroid meteor eclipse solar lunar earth mars venus jupiter saturn \
    satellite station astronaut gravity fossil volcano quake climate weather robot code computer signal
    """

    private static let workWords = """
    office desk chair meeting agenda minutes report budget invoice receipt order client customer supplier \
    project plan task deadline schedule calendar diary email letter memo phone call message note file \
    folder record list form contract policy team manager staff colleague department board review \
    target result profit sale market price cost payment account bank loan stock product service quality \
    design draft edit print copy scan send reply forward archive update check sign approve hire train \
    lead present discuss decide agree deliver launch quarter annual weekly monthly
    """
}

// MARK: - Crazy sentences

/// Silly but grammatical sentences built from words that contain the keys being practised:
/// "The wobbly walrus juggled behind the fuzzy kettle."
public enum CrazySentences {
    static let nouns = """
    cat dog kettle zebra banjo pickle robot wizard quilt yak jellyfish violin pumpkin walrus lamp sock \
    rocket muffin frog bucket giraffe umbrella cactus toaster pirate penguin jar kite hamster owl map box \
    fox queen judge vest wagon igloo onion noodle ladder bicycle sandwich goat lobster trumpet pillow \
    teapot dragon squirrel pebble zucchini taxi jacket parrot
    """.split(separator: " ").map(String.init)

    static let adjectives = """
    purple sleepy fuzzy giant tiny jolly quiet wobbly zany brave lazy shiny grumpy jazzy quick odd bouncy \
    polite sticky velvet wild cheeky dizzy fancy gentle happy kind lucky mighty noisy proud silly frozen \
    hungry crooked spotty
    """.split(separator: " ").map(String.init)

    static let verbs = """
    jumped painted juggled borrowed tickled followed carried whistled squeezed polished kicked zipped \
    quizzed wrapped packed fixed visited hugged chased rescued tossed waxed baked mixed swapped questioned
    """.split(separator: " ").map(String.init)

    static let prepositions = ["over", "under", "beside", "behind", "into", "past", "around", "near", "with"]

    /// English as data, in the same form packs use.
    static let englishGrammar = CrazyGrammar(
        nouns: nouns, adjectives: adjectives, verbs: verbs, prepositions: prepositions, genders: ["m"],
        articles: ["def": ["m": "the"], "ind": ["m": "a"]],
        templates: ["{def1} {a1} {n1} {verb} {prep} {def2} {a2} {n2}.",
                    "{ind1} {n1} {verb} {ind2} {a2} {n2}.",
                    "Every {a1} {n1} {verb} {prep} {ind2} {n2}."],
        personal: nil,
        rewrites: [["\\b([Aa]) (?=[aeiou])", "$1n "]])

    /// `count` sentences whose words favour the focus letters (when any word contains them).
    /// With `wordLetters` (reviewing the keys studied so far), only sentences whose every letter is one of them,
    /// and whose other characters `layout` can type; fewer than `count`, or none, when they can't be built.
    public static func make(focus: [Character], count: Int, rng: inout SeededRandom,
                            language: TypingLanguage = .english, wordLetters: Set<Character>? = nil,
                            layout: KeyboardLayoutMap? = nil) -> [String] {
        language.content.grammar.sentences(focus: focus, count: count, rng: &rng, locale: Locale(identifier: language.rawValue),
                                           onlyLetters: wordLetters, layout: layout)
    }

    /// Whether crazy sentences can be built from just these letters (for "Keys I've studied").
    public static func canBuild(wordLetters: Set<Character>, layout: KeyboardLayoutMap, language: TypingLanguage = .english) -> Bool {
        var rng = SeededRandom(seed: 1)
        return !make(focus: [], count: 1, rng: &rng, language: language, wordLetters: wordLetters, layout: layout).isEmpty
    }

    /// True when every letter of `text` is in `letters` (ignoring case), and every other character is a space or
    /// something `layout` can type (anything, without a layout).
    public static func uses(only letters: Set<Character>, _ text: String, layout: KeyboardLayoutMap? = nil,
                            locale: Locale? = nil) -> Bool {
        let allowed = letters.union(letters.flatMap { String($0).lowercased(with: locale) })
        for unit in text.lowercased(with: locale).typingUnits {
            if unit.isLetter {
                if !allowed.contains(unit) { return false }
            } else if unit.isWhitespace {
                continue
            } else if let layout, !layout.canType(unit) {
                return false
            }
        }
        return true
    }
}

extension CrazyGrammar {
    /// `count` sentences whose words favour the focus letters (80% of picks, when any word contains them).
    /// With `onlyLetters`, only sentences that `CrazySentences.uses(only:)` those letters: fewer than `count`, or none,
    /// when the grammar's words need other letters.
    public func sentences(focus: [Character], count: Int, rng: inout SeededRandom, locale: Locale? = nil,
                          onlyLetters: Set<Character>? = nil, layout: KeyboardLayoutMap? = nil) -> [String] {
        guard let onlyLetters else { return anySentences(focus: focus, count: count, rng: &rng, locale: locale) }
        let fits = { (text: String) in CrazySentences.uses(only: onlyLetters, text, layout: layout, locale: locale) }
        var grammar = self
        // Words with other letters can never fit, so leave them out before building.
        grammar.nouns = nouns.filter { fits($0.split(separator: ":", maxSplits: 1).last.map(String.init) ?? $0) }
        grammar.adjectives = adjectives.filter { $0.split(separator: "/").allSatisfy { fits(String($0)) } }
        grammar.verbs = verbs.filter { $0.split(separator: "/").allSatisfy { fits(String($0)) } }
        grammar.prepositions = prepositions.filter(fits)
        let placeholder = try? NSRegularExpression(pattern: "\\{[^}]*\\}")
        grammar.templates = templates.filter { template in
            let range = NSRange(template.startIndex..., in: template)
            return fits(placeholder?.stringByReplacingMatches(in: template, range: range, withTemplate: " ") ?? template)
        }
        guard count > 0, !grammar.templates.isEmpty, !grammar.nouns.isEmpty, !grammar.verbs.isEmpty else { return [] }
        // Articles and rewrites can still bring in other letters; keep only the sentences that fit.
        var out: [String] = []
        var attempts = max(40, count * 12)
        while out.count < count && attempts > 0 {
            let batch = grammar.anySentences(focus: focus, count: 1, rng: &rng, locale: locale)
            out += batch.filter(fits)
            attempts -= 1
        }
        return out
    }

    private func anySentences(focus: [Character], count: Int, rng: inout SeededRandom, locale: Locale?) -> [String] {
        guard !templates.isEmpty, !nouns.isEmpty, !verbs.isEmpty else { return [] }
        let letters = Set(focus.filter(\.isLetter).flatMap { String($0).lowercased() })
        let rewrites = self.rewrites.compactMap { rule -> (NSRegularExpression, String)? in
            guard rule.count == 2, let regex = try? NSRegularExpression(pattern: rule[0]) else { return nil }
            return (regex, rule[1])
        }
        let personalNouns = Set(personal?.nouns ?? [])
        func pick(_ list: [String]) -> String {
            guard !list.isEmpty else { return "" }
            let rich = list.filter { $0.lowercased().contains(where: { letters.contains($0) }) }
            let pool = !rich.isEmpty && rng.double() < 0.8 ? rich : list
            return pool[rng.int(pool.count)]
        }
        func noun() -> (word: String, gender: String) {
            let entry = pick(nouns)
            let parts = entry.split(separator: ":", maxSplits: 1).map(String.init)
            return parts.count == 2 ? (parts[1], parts[0]) : (entry, genders.first ?? "m")
        }
        func agreeing(_ list: [String], _ gender: String) -> String {
            let forms = pick(list).split(separator: "/").map(String.init)
            let index = genders.firstIndex(of: gender) ?? 0
            return forms.indices.contains(index) ? forms[index] : (forms.first ?? "")
        }
        func adjective(_ gender: String) -> String {
            let forms = pick(adjectives).split(separator: "/").map(String.init)
            let index = genders.firstIndex(of: gender) ?? 0
            return forms.indices.contains(index) ? forms[index] : (forms.first ?? "")
        }
        func article(_ name: String, _ gender: String) -> String {
            guard let forms = articles[name] else { return "" }
            return forms[gender] ?? forms[genders.first ?? "m"] ?? forms.values.sorted().first ?? ""
        }
        return (0..<count).map { _ in
            let n1 = noun(), n2 = noun()
            var values: [String: String] = [
                "n1": n1.word, "n2": n2.word, "a1": adjective(n1.gender), "a2": adjective(n2.gender),
                "verb": agreeing(verbs, n1.gender), "verb2": agreeing(verbs, n2.gender), "prep": pick(prepositions),
                "p2": personalNouns.contains(n2.word) ? (personal?.prefix ?? "") : "",
            ]
            for name in articles.keys {
                values[name + "1"] = article(name, n1.gender)
                values[name + "2"] = article(name, n2.gender)
            }
            var sentence = templates[rng.int(templates.count)]
            for (key, value) in values { sentence = sentence.replacingOccurrences(of: "{\(key)}", with: value) }
            while sentence.contains("  ") { sentence = sentence.replacingOccurrences(of: "  ", with: " ") }
            sentence = sentence.trimmingCharacters(in: .whitespaces)
            for (regex, template) in rewrites {
                let range = NSRange(sentence.startIndex..., in: sentence)
                sentence = regex.stringByReplacingMatches(in: sentence, range: range, withTemplate: template)
            }
            // Turkish capitalises i as İ, so use the language's own rules.
            return sentence.prefix(1).uppercased(with: locale) + sentence.dropFirst()
        }
    }
}
