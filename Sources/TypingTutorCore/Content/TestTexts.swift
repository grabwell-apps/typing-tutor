import Foundation

public struct TestText: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let level: Level
    public let category: String
    public let body: String
    /// Custom texts only: who wrote the text, when given.
    public let author: String?
    /// Custom texts only: the test's own settings, when the text has them.
    public let settings: CustomTestSettings?
    /// Custom texts only: the id of the `CustomText` this test was made from.
    public let customID: UUID?

    public enum Level: String, Sendable, CaseIterable {
        case beginner = "Beginner"
        case intermediate = "Intermediate"
        case advanced = "Advanced"
    }

    public var wordCount: Int { body.split(whereSeparator: { $0 == " " || $0 == "\n" }).count }

    public init(id: String, title: String, level: Level, category: String, body: String,
                author: String? = nil, settings: CustomTestSettings? = nil, customID: UUID? = nil) {
        self.id = id
        self.title = title
        self.level = level
        self.category = category
        self.body = body
        self.author = author
        self.settings = settings
        self.customID = customID
    }
}

/// Original typing-test passages written for Grabwell Typing Tutor.
public enum TestLibrary {
    public static let texts: [TestText] = [
        TestText(id: "weekend-walk", title: "A Weekend Walk", level: .beginner, category: "Everyday", body: """
        On Saturday morning we packed a small bag and set off for the hills behind the town. The air was cool \
        and the path was still wet from the rain. We passed a farm where two horses watched us with calm, \
        curious eyes. Near the top, the trees opened up and we could see the whole valley below us. We sat on \
        a flat rock, shared a flask of tea, and talked about nothing in particular. On the way down, the sun \
        came out and the fields turned a bright, clean green. By the time we reached home our legs were tired, \
        but our heads felt clear. It is funny how a simple walk can fix a long week. We have already planned \
        the next one, and this time we will take a better map and a few more sandwiches.
        """),
        TestText(id: "kitchen-garden", title: "The Kitchen Garden", level: .beginner, category: "Nature", body: """
        A kitchen garden does not need to be large. A sunny corner, a few pots and some good soil are enough \
        to begin. Herbs are a kind first choice because they grow quickly and forgive small mistakes. Mint will \
        spread if you let it, so keep it in its own pot. Basil likes warmth and a drink of water every morning. \
        Lettuce can be picked a few leaves at a time, and it keeps growing back for weeks. The best part is not \
        the harvest but the habit. Each day you step outside, look closely, and notice what has changed. A new \
        leaf, a first flower, a small green tomato hiding under the stems. Over a summer, those small moments \
        add up to something that feels a lot like patience.
        """),
        TestText(id: "how-bridges-stand", title: "How Bridges Stand", level: .intermediate, category: "Science", body: """
        Every bridge is an argument with gravity. The weight of the deck, the traffic and even the wind must \
        travel somewhere, and engineers decide exactly where. In a beam bridge the load bends the deck, \
        squeezing its top and stretching its bottom, so the span stays short. An arch turns that load into \
        compression, pushing outward into the ground on either side; stone is excellent at resisting being \
        squeezed, which is why Roman arches still stand. Suspension bridges do the opposite. Their decks hang \
        from steel cables that are pulled tight, and those cables pass over tall towers before being anchored \
        deep in the earth. Cable-stayed bridges look similar but connect the deck directly to the towers with \
        many straight cables. Each design is a trade between span, cost, material and site, and the best \
        bridges make that trade look effortless.
        """),
        TestText(id: "small-workshop", title: "Notes from a Small Workshop", level: .intermediate, category: "Business", body: """
        When we opened the workshop, we thought the hard part would be the craft. It turned out the hard part \
        was everything around it: quotes, invoices, delivery dates and the endless email. Our first rule was \
        simple. Reply within one working day, even if the answer is "we need more time." Customers rarely mind \
        waiting; they mind silence. Our second rule was to write things down. Every order now has a short \
        sheet with the size, the finish, the price and the promised date, and both sides sign it. Arguments \
        about what was agreed have almost disappeared. Finally, we learned to say no. Not every job is a good \
        job, and a project that does not fit our tools or our calendar will cost more than it pays. Saying no \
        politely, and early, has protected both our evenings and our reputation.
        """),
        TestText(id: "deep-sea-light", title: "Light in the Deep Sea", level: .advanced, category: "Nature", body: """
        Below about two hundred metres, sunlight fades into a blue dusk, and below a thousand metres it \
        vanishes entirely. Yet the deep ocean is not completely dark. Many of its inhabitants make their own \
        light through bioluminescence, a chemical reaction in which an enzyme helps a molecule release energy \
        as a glow. Some fish dangle a glowing lure to attract curious prey; others flash suddenly to startle a \
        predator, then slip away while it hesitates. Certain shrimp spew a luminous cloud the way an octopus \
        releases ink. Perhaps the cleverest trick is counter-illumination: a faint light on an animal's belly \
        matches the dim glow from above, erasing the silhouette a hunter below would otherwise see. Most of \
        this light is blue or green, the colours that travel farthest through seawater, and many deep-sea eyes \
        are tuned to exactly those wavelengths.
        """),
        TestText(id: "memory-songs", title: "Why Songs Stay With Us", level: .advanced, category: "Science", body: """
        Few things are as stubborn as a song you heard years ago. You may forget a phone number within \
        minutes, yet recall every word of a chorus from childhood. Part of the reason is structure: melodies \
        divide information into predictable chunks, and rhyme and rhythm give each chunk a shape the brain can \
        anticipate. When the first line plays, the next is half-retrieved before you reach it. Emotion helps \
        too. Music tends to arrive during moments that matter (a celebration, a long drive, a difficult \
        winter) and memories formed with strong feelings are consolidated more firmly. Repetition finishes the \
        job; a popular song might be heard hundreds of times without any deliberate effort. Teachers have used \
        this for centuries, setting alphabets, multiplication tables and even legal codes to simple tunes, \
        because a melody can carry facts further than plain words.
        """),
        TestText(id: "numbers-at-work", title: "Numbers at Work", level: .advanced, category: "Numbers", body: """
        The quarterly report arrived on 14 March. Sales rose from 18,450 units to 21,920, an increase of \
        about 18.8%. The northern region contributed 7,310 units, the southern region 6,045 and online orders \
        the remaining 8,565. Average delivery time fell from 4.6 days to 3.2 days after the new warehouse \
        opened at 27 Harbour Road. Returns dropped to 2.1% of orders, the lowest figure since 2019. The team \
        set three goals for the next quarter: reach 24,000 units, keep returns under 2%, and answer 95% of \
        support tickets within 12 hours. The budget for the campaign is 36,500, split 60/40 between digital \
        and print. A review meeting is booked for 9:30 on 2 June in room 4B.
        """),
    ]
}

extension TestText {
    public static let customCategory = "Your texts"

    /// A test made from text the user added. The level is estimated from average word length.
    public init(custom: CustomText) {
        let words = custom.body.split(separator: " ")
        let letters = words.reduce(0) { $0 + $1.count }
        let average = words.isEmpty ? 0 : Double(letters) / Double(words.count)
        let level: Level = average < 4.6 ? .beginner : average < 5.3 ? .intermediate : .advanced
        self.init(id: "custom-\(custom.id.uuidString)", title: custom.title, level: level,
                  category: Self.customCategory, body: custom.body, author: custom.author,
                  settings: custom.settings, customID: custom.id)
    }

    public var isCustom: Bool { category == Self.customCategory }
}

// MARK: - Display names

extension TestText.Level {
    /// The level in the interface language. `rawValue` stays English: it identifies the level in data.
    public var title: String {
        switch self {
        case .beginner: return String(localized: "Beginner")
        case .intermediate: return String(localized: "Intermediate")
        case .advanced: return String(localized: "Advanced")
        }
    }
}

extension TestText {
    /// The category in the interface language. Categories from the online library that Grabwell Typing Tutor doesn't know
    /// are shown as they are.
    public var categoryTitle: String {
        switch category {
        case "Everyday": return String(localized: "Everyday")
        case "Nature": return String(localized: "Nature")
        case "Science": return String(localized: "Science")
        case "Business": return String(localized: "Business")
        case "Numbers": return String(localized: "Numbers")
        case "History": return String(localized: "History")
        case "General": return String(localized: "General")
        case Self.customCategory: return String(localized: "Your texts")
        default: return category
        }
    }
}
