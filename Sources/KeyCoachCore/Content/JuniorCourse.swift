import Foundation

/// The Junior Typing Course, for ages about 10–13. It teaches the same physical key groups as the
/// touch course (so it works on any layout), with shorter drills, words and sentences about school,
/// sport, animals, space and games, easier lesson checks, and a Bubble Pop round to end each lesson.
public enum JuniorCourse {
    public static let title = String(localized: "Junior Typing Course")

    /// The touch course's key groups with summaries written for younger learners.
    public static let lessons: [LessonPlan] = {
        let summaries = [
            String(localized: "Find the home keys by touch. The small bumps on two keys tell your index fingers where to rest."),
            String(localized: "Your middle fingers reach one row up, then jump straight back home."),
            String(localized: "Index fingers reach up for two more keys. Keep the other fingers resting on the home row."),
            String(localized: "Index fingers stretch toward the middle of the keyboard. Small moves, then back home."),
            String(localized: "Ring fingers reach up. They are often the trickiest fingers, so take it slowly."),
            String(localized: "Curl your middle and index fingers down to the bottom row and back."),
            String(localized: "Index fingers cover the middle of the bottom row."),
            String(localized: "Little fingers reach up, and the ring finger finds the full stop."),
            String(localized: "The last few letters. After this lesson you can type any word."),
            String(localized: "Hold Shift with the little finger of the other hand to make capitals."),
            String(localized: "Reach two rows up for the numbers: scores, dates and times."),
            String(localized: "Finish the number row with your right hand."),
            String(localized: "Question marks, exclamation marks and other symbols for your own writing."),
        ]
        return Curriculum.lessons.map { plan in
            LessonPlan(id: plan.id, title: plan.title, summary: summaries[plan.id], newKeyCodes: plan.newKeyCodes,
                       addsCapitals: plan.addsCapitals, addsShiftedSymbols: plan.addsShiftedSymbols)
        }
    }()

    /// No paragraph drill; each lesson ends with a short game after the lesson check.
    public static let exercises: [ExerciseKind] = [.keyIntro, .keyDrill, .wordDrill, .sentenceDrill, .exam, .game]

    /// Accuracy a lesson check asks for at most; a lower goal in Settings still applies.
    public static let maxRequiredAccuracy = 90.0

    public static func requiredSpeed(lesson index: Int) -> Double {
        if index >= 10 { return 8 } // numbers and symbols
        return min(7 + Double(index), 15)
    }

    public static let gameSeconds: TimeInterval = 60

    /// Characters for the lesson's Bubble Pop round: everything learned so far, with the lesson's
    /// new characters three times as likely.
    public static func gameCharacters(lesson index: Int, layout: KeyboardLayoutMap) -> [Character] {
        let new = Curriculum.newCharacters(lesson: index, layout: layout)
        let known = Curriculum.knownCharacters(through: index, layout: layout).filter { !$0.isWhitespace }.sorted()
        return new + new + new + known
    }

    // MARK: - Text

    static func text(for kind: ExerciseKind, lesson index: Int, layout: KeyboardLayoutMap, seed: UInt64, length: Double,
                     language: TypingLanguage = .english) -> String {
        func scaled(_ n: Int, minimum: Int) -> Int { max(minimum, Int((Double(n) * length).rounded())) }
        var rng = SeededRandom(seed: seed)
        let newChars = Curriculum.newCharacters(lesson: index, layout: layout)
        let known = Curriculum.knownCharacters(through: index, layout: layout)
        let plan = lessons[index]
        switch kind {
        case .keyIntro:
            return Curriculum.text(for: .keyIntro, lesson: index, layout: layout, seed: seed)
        case .keyDrill:
            return Curriculum.keyDrill(newChars: newChars, known: known, rng: &rng, lines: scaled(4, minimum: 3))
        case .wordDrill:
            let words = drillWords(newChars: newChars, known: known, plan: plan, count: scaled(24, minimum: 12), rng: &rng,
                                   language: language)
            return Curriculum.lines(of: words, perLine: 6)
        case .sentenceDrill:
            return sentences(newChars: newChars, known: known, plan: plan, count: scaled(3, minimum: 2), rng: &rng,
                             language: language).joined(separator: "\n")
        case .paragraphDrill:
            return sentences(newChars: newChars, known: known, plan: plan, count: scaled(4, minimum: 3), rng: &rng,
                             language: language).joined(separator: " ")
        case .exam:
            return sentences(newChars: newChars, known: known, plan: plan, count: 4, rng: &rng, language: language)
                .joined(separator: " ")
        case .game:
            return ""
        }
    }

    /// Junior words first. While the keys learned so far make too few of them, the general word
    /// bank fills in, as in the touch course.
    static func drillWords(newChars: [Character], known: Set<Character>, plan: LessonPlan, count: Int,
                           rng: inout SeededRandom, language: TypingLanguage = .english) -> [String] {
        let lowerKnown = known.filter { !$0.isUppercase }
        let junior = language.juniorWords.filter { $0.typingUnits.allSatisfy { lowerKnown.contains($0) } }
        guard junior.count >= 12 else {
            return Curriculum.drillWords(newChars: newChars, known: known, plan: plan, count: count, rng: &rng,
                                         language: language)
        }
        let newLower = Set(newChars.map { Character($0.lowercased()) })
        let focused = junior.filter { $0.contains(where: { newLower.contains($0) }) }
        var picks: [String] = (0..<count).map { _ in
            !focused.isEmpty && rng.double() < 0.7 ? focused[rng.int(focused.count)] : junior[rng.int(junior.count)]
        }
        if plan.addsCapitals {
            picks = picks.enumerated().map { i, w in i % 2 == 0 ? w.prefix(1).uppercased() + w.dropFirst() : w }
        } else if plan.addsShiftedSymbols, !newChars.isEmpty {
            picks = picks.map { word in
                let symbol = newChars[rng.int(newChars.count)]
                return rng.double() < 0.5 ? "\(symbol)\(word)" : "\(word)\(symbol)"
            }
        } else if newChars.contains(where: \.isNumber) {
            picks = picks.map { word in
                rng.double() < 0.5 ? String((0..<(1 + rng.int(3))).map { _ in newChars[rng.int(newChars.count)] }) : word
            }
        }
        return picks
    }

    /// Junior sentences that fit the keys learned so far, preferring ones with the new keys.
    /// Before capitals and punctuation are taught, sentences are shown in lower case without them.
    static func sentences(newChars: [Character], known: Set<Character>, plan: LessonPlan, count: Int,
                          rng: inout SeededRandom, language: TypingLanguage = .english) -> [String] {
        let fits = language.juniorSentences.map { adapt($0, to: known) }.filter { $0.typingUnits.allSatisfy { known.contains($0) } }
        if fits.count >= count {
            let newSet = Set(newChars)
            let focused = fits.filter { $0.contains(where: { newSet.contains($0) }) }
            return rng.sample(focused.count >= count ? focused : fits, count: count)
        }
        // Too few keys for real sentences yet: phrases of drill words.
        return (0..<count).map { _ in
            drillWords(newChars: newChars, known: known, plan: plan, count: 6, rng: &rng, language: language)
                .joined(separator: " ")
        }
    }

    /// Rewrites a sentence with only what has been taught: lower case before capitals, a full stop
    /// in place of an untaught !, and untaught commas and full stops left out. Questions keep their
    /// ? (a question ending in a full stop reads wrongly), so they wait until ? is taught.
    static func adapt(_ sentence: String, to known: Set<Character>) -> String {
        var s = sentence
        if s.contains(where: { $0.isUppercase && !known.contains($0) }) { s = s.lowercased() }
        var out = ""
        for c in s {
            if known.contains(c) || c.isLetter || c.isNumber { out.append(c); continue }
            // Without the apostrophe "l'école" can't be written; keep the sentence as it is so it's left out.
            if c == "'" { return sentence }
            if c == "?" { out.append(c); continue }
            if c == "!" && known.contains(".") { out.append("."); continue }
            // Any other untaught mark is dropped.
        }
        // French puts a space before ! and ; so a replaced or dropped mark can leave "mot ." or two spaces.
        while out.contains("  ") { out = out.replacingOccurrences(of: "  ", with: " ") }
        out = out.replacingOccurrences(of: " .", with: ".").replacingOccurrences(of: " ,", with: ",")
        return out.trimmingCharacters(in: .whitespaces)
    }
}

/// Words for the junior course: school, sport, nature, animals, space, games, food and friends.
/// Lower case letters only; drills use the ones whose letters are already learned.
public enum JuniorWords {
    public static let english: [String] = {
        var seen = Set<String>()
        return raw.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init).filter { seen.insert($0).inserted }
    }()

    private static let raw = """
    dad sad add all fall ask asks salad lads flask skill skills kid kids ski skis skid sled slide slides lake \
    leaf field fields idea ideas desk desks lid ride rides rule rules sure fur fire free tree trees street \
    school class teacher lesson homework project science history maths art music drama library pencil ruler \
    eraser notebook folder chair board lunch break bell team coach match goal score kick pass shoot dribble \
    tackle sprint relay race jump swim dive skate bike climb hike camp tent torch map compass river forest \
    hill valley island beach wave shell sand cliff cave rock fossil volcano planet comet rocket orbit moon \
    star galaxy robot laser code coder game level quest puzzle maze castle dragon knight wizard spell potion \
    treasure pirate ship sail anchor jungle tiger lion zebra giraffe panda koala eagle falcon owl parrot \
    dolphin whale shark turtle frog lizard snake spider beetle bee ant horse pony puppy kitten rabbit hamster \
    friend family sister brother cousin uncle aunt grandma grandpa birthday party cake pizza pasta apple \
    banana mango lemon cherry berry juice snack picnic garden flower seed branch nest storm thunder rain \
    snow cloud wind sunny cold warm summer winter autumn spring holiday weekend morning evening night dream \
    plan smart brave kind funny quick quiet loud happy proud ready lucky super great cool amazing epic win \
    lose draw cheer laugh smile share help build paint write read sing dance play run walk throw catch fly \
    kite drum guitar piano band song stage show film photo camera story book page chapter poem joke riddle \
    quiz test mark prize medal trophy cup final champion player keeper captain referee whistle stadium \
    crowd pool track court net bat racket helmet boots kit uniform bag bus train ferry plane station \
    museum zoo farm market park bridge tower city town village street path trail gate fence den hut
    """
}

/// Original practice sentences for the junior course (no names, brands or quotations).
public enum JuniorSentences {
    public static let english: [String] = [
        "Our class built a robot that can follow a line.",
        "The goalkeeper jumped high and caught the ball.",
        "We planted beans in the school garden last spring.",
        "A dolphin can hear sounds far under the water.",
        "The library has a whole shelf of dragon stories.",
        "Our team practised passing until it felt easy.",
        "The comet left a bright tail across the night sky.",
        "She solved the puzzle before the timer ran out.",
        "He wrote a short story about a brave pirate.",
        "Owls can turn their heads almost all the way round.",
        "We camped by the lake and cooked dinner on a stove.",
        "The science fair is next week, so we need a plan.",
        "Bees visit hundreds of flowers every day.",
        "Our teacher showed us how volcanoes are formed.",
        "The music club meets after lunch in the hall.",
        "A good map and a compass will keep you on the trail.",
        "We practised our play until everyone knew their lines.",
        "The new game has a secret level behind the waterfall.",
        "Turtles can live for a very long time.",
        "After the match, both teams shook hands.",
        "He keeps his football boots by the back door.",
        "The rocket climbed slowly, then shot into the clouds.",
        "Write your name at the top of the page.",
        "Our class voted to raise money for the animal shelter.",
        "The puppy chased its tail until it fell over.",
        "Rain stopped the race, so we played board games instead.",
        "She swam two lengths of the pool without stopping.",
        "A spider spins a new web almost every day.",
        "The bus was late, so we ran to the gate.",
        "We made a model of the solar system from paper.",
        "Giraffes sleep for only a few hours each night.",
        "The drum beat got faster and faster.",
        "He found a fossil of a tiny shell on the beach.",
        "Practise a little every day and your fingers will learn.",
        "Keep your eyes on the screen, not on your hands.",
        "The best players are calm, kind and fair.",
        "We built a den in the woods with fallen branches.",
        "Our coach says every mistake teaches us something.",
        "The quiz had ten questions about great inventions.",
        "The snow was deep enough to build a huge snowman.",
        "Lunch today is pasta, salad and fresh fruit.",
        "She trained her dog to sit, wait and roll over.",
        "The wind lifted our kite high above the field.",
        "We read a chapter of the book together each morning.",
        "The hamster stored seeds in its cheeks.",
        "Our team scored in the last minute and the crowd cheered.",
        "He learned to code a simple maze game.",
        "The moon looked huge as it rose over the hills.",
        "Bring a water bottle and a jacket on the trip.",
        "Penguins cannot fly, but they swim very well.",
        "The art room smelled of paint and fresh paper.",
        "We counted the stars until we fell asleep.",
        "Every planet travels around the sun at its own speed.",
        "The castle had thick walls and a deep moat.",
        "Our bikes were muddy after the ride through the forest.",
        "A good friend listens and helps when things go wrong.",
        "The test was hard, but she stayed calm and did her best.",
        "We cheered when the last runner crossed the line.",
        // Numbers 1 to 5 only, for the left-hand numbers lesson.
        "Our team won the match 3 to 1.",
        "We need 12 eggs and 2 cups of flour.",
        "There are 24 pupils in our class.",
        "The trip takes 45 minutes by bus.",
        "She scored 15 points in the second half.",
        // Any digits.
        "The museum opens at 9 and closes at 5.",
        "The tallest tree in the park is 30 metres high.",
        "Our school has 680 pupils and 1 hamster.",
        "The race was 800 metres, twice round the track.",
        "We collected 976 bottle tops for the art project.",
        // Question and exclamation marks, for the symbols lesson.
        "Can you guess how many legs a spider has?",
        "What a fantastic goal!",
        "Are you ready for the quiz?",
        "Watch out for the falling snow!",
        "Which planet is closest to the sun?",
        "We won the cup!",
    ]
}
