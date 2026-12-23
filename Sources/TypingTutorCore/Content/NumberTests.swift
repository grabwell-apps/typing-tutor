import Foundation

/// Original number-typing tests: figures in sentences, dates and times, and a column of figures typed one per line
/// (good on the number pad). Spanish uses a decimal comma and a full stop for thousands; French a decimal comma
/// and a space for thousands in numbers of five digits or more; Brazilian Portuguese a decimal comma and a full
/// stop for thousands, with prices in reais written "R$ 2,40".
public enum NumberTests {
    public static let category = "Numbers"

    public static func texts(for language: TypingLanguage) -> [TestText] {
        language.content.numberTests
    }

    static let english: [TestText] = [
        TestText(id: "num-prices", title: "Prices and Quantities", level: .beginner, category: category, body: """
        The shop sold 24 apples, 18 pears and 7 melons on Monday. On Tuesday it sold 31 apples, 12 pears and 9 \
        melons. A bag of 6 rolls costs 2.40 and a loaf of bread costs 3.15. Milk is 1.09 a litre, so 4 litres cost \
        4.36. The cafe next door ordered 150 cups, 75 plates and 60 spoons for its opening on June 14. By the end \
        of the week the shop had taken 1,286.50 in all, which was 212 more than the week before.
        """),
        TestText(id: "num-dates", title: "Dates, Times and Numbers", level: .intermediate, category: category, body: """
        The train leaves platform 3 at 07:45 and arrives at 10:20, a journey of 2 hours and 35 minutes. On 12 \
        March 2026 the museum had 4,317 visitors, and on 13 March it had 3,908. Room 214 is on the second floor; \
        rooms 301 to 318 are on the third. Call extension 5521 before 17:30, or write to box 880. The report lists \
        96 schools, 1,450 teachers and 27,600 pupils, and it is 48 pages long. Flight 762 was delayed by 40 \
        minutes, so it landed at 22:05 instead of 21:25.
        """),
        TestText(id: "num-column", title: "A Column of Figures", level: .advanced, category: category,
                 body: column(["4821", "307", "15.75", "9064", "250", "1.5", "38.20", "7713", "602", "84.99", "12",
                               "5530", "246.10", "93", "1008", "71.25", "360", "4.75", "8192", "57", "640.80",
                               "2915", "19.99", "730", "6", "4488", "105.50", "321", "77.70", "9900"])),
    ]




    /// One figure per line, each ended with Return.
    static func column(_ figures: [String]) -> String { figures.joined(separator: "\n") }
}
