import Testing
@testable import UsageCore

private let line = "Plenty of mana left."

private func letters(
    motion: Bool = true, typing: String = "", typed: Int = 0, shownLine: String? = nil
) -> Int {
    TypedLine.letters(line, motionAllowed: motion, progress: (typing, typed), shownLine: shownLine)
}

@Suite struct TypedLineTests {
    @Test func typesANewLineOnAnOpenPanel() {
        #expect(TypedLine.types(line, isVisible: true, motionAllowed: true, shownLine: nil))
        #expect(TypedLine.types(line, isVisible: true, motionAllowed: true, shownLine: "Another line."))
    }

    @Test func doesNotTypeALineAlreadyShownSinceTheOpen() {
        #expect(!TypedLine.types(line, isVisible: true, motionAllowed: true, shownLine: line))
    }

    @Test func doesNotTypeWhenClosedOrStill() {
        #expect(!TypedLine.types(line, isVisible: false, motionAllowed: true, shownLine: nil))
        #expect(!TypedLine.types(line, isVisible: true, motionAllowed: false, shownLine: nil))
    }

    @Test func closedOrNewLineShowsNoLetterSoItNeverFlashes() {
        #expect(letters() == 0)
        #expect(letters(typing: "Another line.", typed: 13, shownLine: "Another line.") == 0)
    }

    @Test func followsTheTypingInProgress() {
        #expect(letters(typing: line, typed: 4, shownLine: line) == 4)
    }

    /// Coming back from Settings the view is new and has typed nothing.
    @Test func aShownLineIsWholeAtOnce() {
        #expect(letters(shownLine: line) == line.count)
    }

    @Test func withoutMotionTheLineIsWhole() {
        #expect(letters(motion: false) == line.count)
        #expect(letters(motion: false, typing: line, typed: 3) == line.count)
    }
}
