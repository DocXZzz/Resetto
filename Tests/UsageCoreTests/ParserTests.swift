import Foundation
import Testing
@testable import UsageCore

@Suite struct ParserTests {
    let fetchedAt = Date(timeIntervalSince1970: 1_796_880_000)

    @Test func okFixtureYieldsSessionAndWeekly() throws {
        let snapshot = try UsageResponseParser.parse(Fixtures.data("usage-ok"), fetchedAt: fetchedAt)
        #expect(snapshot.session.utilization == 66.0)
        let reset = try #require(snapshot.session.resetsAt)
        #expect(abs(reset.timeIntervalSince1970 - 1_796_882_999.901992) < 0.001)
        let weekly = try #require(snapshot.weekly)
        #expect(weekly.utilization == 9.0)
        #expect(abs(try #require(weekly.resetsAt).timeIntervalSince1970 - 1_797_433_199.902013) < 0.001)
        #expect(snapshot.fetchedAt == fetchedAt)
    }

    @Test func nullsFixtureHasNoResetAndNoWeekly() throws {
        let snapshot = try UsageResponseParser.parse(Fixtures.data("usage-nulls"), fetchedAt: fetchedAt)
        #expect(snapshot.session.utilization == 0)
        #expect(snapshot.session.resetsAt == nil)
        #expect(snapshot.weekly == nil)
    }

    @Test func missingFiveHourIsFormatChanged() throws {
        let data = try Fixtures.data("usage-missing-five")
        #expect(throws: UsageFetchError.formatChanged) {
            try UsageResponseParser.parse(data, fetchedAt: fetchedAt)
        }
    }

    @Test func nonJSONIsFormatChanged() {
        #expect(throws: UsageFetchError.formatChanged) {
            try UsageResponseParser.parse(Data("<html>".utf8), fetchedAt: fetchedAt)
        }
    }

    @Test func topLevelArrayIsFormatChanged() {
        #expect(throws: UsageFetchError.formatChanged) {
            try UsageResponseParser.parse(Data("[1,2]".utf8), fetchedAt: fetchedAt)
        }
    }

    @Test func nonNumericUtilizationIsFormatChanged() {
        let json = #"{"five_hour": {"utilization": "high", "resets_at": null}}"#
        #expect(throws: UsageFetchError.formatChanged) {
            try UsageResponseParser.parse(Data(json.utf8), fetchedAt: fetchedAt)
        }
    }

    @Test func unparsableResetTimeOnFiveHourIsFormatChanged() {
        let json = #"{"five_hour": {"utilization": 5, "resets_at": "tomorrow"}}"#
        #expect(throws: UsageFetchError.formatChanged) {
            try UsageResponseParser.parse(Data(json.utf8), fetchedAt: fetchedAt)
        }
    }

    @Test func invalidWeeklyIsDroppedNotFatal() throws {
        let json = #"{"five_hour": {"utilization": 5, "resets_at": null}, "seven_day": "oops"}"#
        let snapshot = try UsageResponseParser.parse(Data(json.utf8), fetchedAt: fetchedAt)
        #expect(snapshot.weekly == nil)
    }

    @Test func unknownTopLevelKeysAreIgnored() throws {
        let json = #"{"five_hour": {"utilization": 12.5, "resets_at": null}, "brand_new": {"a": [1, 2]}}"#
        let snapshot = try UsageResponseParser.parse(Data(json.utf8), fetchedAt: fetchedAt)
        #expect(snapshot.session.utilization == 12.5)
    }

    @Test func utilizationAboveHundredIsKept() throws {
        let json = #"{"five_hour": {"utilization": 103.2, "resets_at": null}}"#
        let snapshot = try UsageResponseParser.parse(Data(json.utf8), fetchedAt: fetchedAt)
        #expect(snapshot.session.utilization == 103.2)
    }

    @Test(arguments: [
        ("2026-12-10T15:40:00Z", 1_796_917_200.0),
        ("2026-12-10T15:40:00.123456+00:00", 1_796_917_200.123456),
        ("2026-12-10T22:40:00+07:00", 1_796_917_200.0),
    ])
    func resetTimeFormats(string: String, expected: Double) throws {
        let json = #"{"five_hour": {"utilization": 1, "resets_at": "\#(string)"}}"#
        let snapshot = try UsageResponseParser.parse(Data(json.utf8), fetchedAt: fetchedAt)
        let reset = try #require(snapshot.session.resetsAt)
        #expect(abs(reset.timeIntervalSince1970 - expected) < 0.001)
    }
}
