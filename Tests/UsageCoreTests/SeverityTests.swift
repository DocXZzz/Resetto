import Testing
@testable import UsageCore

@Suite struct SeverityTests {
    @Test(arguments: [
        (74.9, 74), (99.6, 99), (-1.0, 0), (103.2, 103), (0.0, 0), (100.0, 100),
    ])
    func displayPercentFloorsAndClampsAtZero(input: Double, expected: Int) {
        #expect(displayPercent(input) == expected)
    }

    @Test func displayPercentSurvivesNonFiniteValues() {
        #expect(displayPercent(.nan) == 0)
        #expect(displayPercent(.infinity) >= 100)
        #expect(displayPercent(-.infinity) == 0)
    }

    @Test(arguments: [
        (0, UsageSeverity.normal), (74, .normal), (75, .warning), (89, .warning),
        (90, .critical), (99, .critical), (100, .limit), (140, .limit),
    ])
    func severityFromDisplayPercent(percent: Int, expected: UsageSeverity) {
        #expect(UsageSeverity(displayPercent: percent) == expected)
    }

    @Test func limitOutranksCritical() {
        #expect(UsageSeverity.limit > .critical)
        #expect(UsageSeverity.critical > .warning)
        #expect(UsageSeverity.warning > .normal)
    }

    @Test func symbolNamesPerSeverity() {
        #expect(UsageSeverity.normal.symbolName == nil)
        #expect(UsageSeverity.warning.symbolName == "exclamationmark.triangle.fill")
        #expect(UsageSeverity.critical.symbolName == "exclamationmark.octagon.fill")
        #expect(UsageSeverity.limit.symbolName == "hourglass")
    }
}
