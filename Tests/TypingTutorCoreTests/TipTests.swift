import Testing
@testable import TypingTutorCore

struct TipTests {
    @Test func everyLessonHasATipAndTipsAreDistinct() {
        #expect(Set(TypingTips.all.map(\.id)).count == TypingTips.all.count)
        #expect(Set(TypingTips.all.map(\.title)).count == TypingTips.all.count)
        for id in CourseID.allCases {
            let course = Course.with(id)
            for lesson in course.lessons.indices {
                let tip = TypingTips.tip(course: id, lesson: lesson)
                #expect(TypingTips.all.contains(tip))
            }
        }
        // The keypad course talks about the keypad, not the letter keys.
        #expect(TypingTips.tip(course: .numpad, lesson: 0).id == "keypadHome")
        #expect(TypingTips.gettingReady.first?.id == "posture")
        // The first lesson's tip doesn't repeat the getting-ready points shown above it, and capitals get the Shift tip.
        #expect(!TypingTips.gettingReady.contains(TypingTips.tip(course: .touch, lesson: 0)))
        #expect(TypingTips.tip(course: .touch, lesson: 9).id == "shift")
    }
}
