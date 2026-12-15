import Testing
@testable import UsageCore

private func glance(_ visible: Bool, _ percent: Int?, motion: Bool = true) -> PanelGlance {
    PanelGlance(visible: visible, percent: percent, motionAllowed: motion)
}

@Suite struct LastShownTests {
    @Test func openPanelStoresWhatItShows() {
        #expect(lastShownUsed(after: glance(true, 42), from: glance(false, 42), lastShown: nil) == 42)
        #expect(lastShownUsed(after: glance(true, 50), from: glance(true, 42), lastShown: 42) == 50)
    }

    @Test func hiddenPanelKeepsTheLastShownValue() {
        #expect(lastShownUsed(after: glance(false, 5), from: glance(false, 93), lastShown: 93) == 93)
        #expect(lastShownUsed(after: glance(false, 5), from: glance(false, 5), lastShown: nil) == nil)
    }

    @Test func openingAfterAResetKeepsTheOldValueSoTheRefillPlays() {
        #expect(lastShownUsed(after: glance(true, 5), from: glance(false, 5), lastShown: 93) == 93)
    }

    @Test func fetchDuringARefillKeepsTheOldValue() {
        #expect(lastShownUsed(after: glance(true, 6), from: glance(true, 5), lastShown: 93) == 93)
    }

    @Test func closingDuringARefillCountsAsShown() {
        #expect(lastShownUsed(after: glance(false, 5), from: glance(true, 5), lastShown: 93) == 5)
    }

    @Test func dropWithoutMotionIsStoredAtOnceAndNeverReplays() {
        let stored = lastShownUsed(
            after: glance(true, 5, motion: false), from: glance(true, 93, motion: false), lastShown: 93)
        #expect(stored == 5)
        #expect(lastShownUsed(
            after: glance(true, 5), from: glance(true, 5, motion: false), lastShown: stored) == 5)
    }

    @Test func turningMotionOffDuringARefillStoresTheNewValue() {
        #expect(lastShownUsed(after: glance(true, 5, motion: false), from: glance(true, 5), lastShown: 93) == 5)
    }

    @Test func unknownPercentChangesNothing() {
        #expect(lastShownUsed(after: glance(true, nil), from: glance(true, 42), lastShown: 42) == 42)
        #expect(lastShownUsed(after: glance(false, nil), from: glance(true, nil), lastShown: 42) == 42)
    }
}
