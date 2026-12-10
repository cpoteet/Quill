import Foundation
import Testing
@testable import QuillKit

private func makeRemote(status: String, type: String = "post") throws -> PostItem {
    let json = """
    {"id":1,"type":"\(type)",
     "title":{"rendered":"T"},"content":{"rendered":""},"excerpt":{"rendered":""},
     "status":"\(status)","date":"2026-03-04T09:00:00",
     "modified":"2026-03-04T09:00:00","slug":"s","link":"https://example.com"}
    """
    return .remote(try JSONDecoder().decode(WPPost.self, from: Data(json.utf8)))
}

private func makeLocal(type: String) -> PostItem {
    .local(LocalDraft(id: 1, title: "T", content: "", excerpt: "", type: type,
                      footnotes: "", createdAt: Date(), updatedAt: Date()))
}

@Suite struct PostListRowSubtitleTests {

    @Test func remotePostsPairTheDateWithTheStatus() throws {
        #expect(try PostListRow.subtitle(for: makeRemote(status: "publish"), dateText: "Mar 4, 2026") == "Mar 4, 2026 \u{00B7} Published")
        #expect(try PostListRow.subtitle(for: makeRemote(status: "draft"), dateText: "Mar 4, 2026") == "Mar 4, 2026 \u{00B7} Draft")
        #expect(try PostListRow.subtitle(for: makeRemote(status: "future"), dateText: "Mar 4, 2026") == "Mar 4, 2026 \u{00B7} Scheduled")
    }

    @Test func pagesShowTheStatusWithoutADate() throws {
        #expect(try PostListRow.subtitle(for: makeRemote(status: "publish", type: "page"), dateText: "Mar 4, 2026") == "Published")
        #expect(try PostListRow.subtitle(for: makeRemote(status: "pending", type: "page"), dateText: "Mar 4, 2026") == "Pending")
    }

    @Test func localDraftsNameTheirType() {
        #expect(PostListRow.subtitle(for: makeLocal(type: "post"), dateText: "") == "Post Draft")
        #expect(PostListRow.subtitle(for: makeLocal(type: "page"), dateText: "") == "Page Draft")
    }

    @Test func anUnknownStatusIsCapitalisedRatherThanDropped() throws {
        #expect(PostListRow.statusLabel("archived") == "Archived")
        #expect(try PostListRow.subtitle(for: makeRemote(status: "archived"), dateText: "Mar 4, 2026") == "Mar 4, 2026 \u{00B7} Archived")
    }

    @Test func theTwoStatusesWordPressNamesDifferentlyAreTranslated() {
        #expect(PostListRow.statusLabel("publish") == "Published")
        #expect(PostListRow.statusLabel("future") == "Scheduled")
    }

    @Test func anUnparseableDateFallsBackToItsFirstTenCharacters() {
        #expect(PostListRow.formattedDate("not-a-date-at-all") == "not-a-date")
    }

    @Test func theDateShownIsTheUTCDateInLocalTime() throws {
        let json = #"{"id":1,"type":"post","title":{"rendered":"T"},"content":{"rendered":""},"excerpt":{"rendered":""},"status":"future","date":"2026-03-20T12:00:00","date_gmt":"2026-03-04T12:00:00","modified":"2026-03-04T09:00:00","slug":"s","link":"https://example.com"}"#
        let post = try JSONDecoder().decode(WPPost.self, from: Data(json.utf8))
        let utcNoon = try #require(ISO8601DateFormatter().date(from: "2026-03-04T12:00:00Z"))
        #expect(PostListRow.dateText(for: post) == utcNoon.formatted(date: .abbreviated, time: .omitted))
    }

    @Test func aPostWithoutAUTCDateShowsItsSiteDate() throws {
        let json = #"{"id":1,"type":"post","title":{"rendered":"T"},"content":{"rendered":""},"excerpt":{"rendered":""},"status":"draft","date":"2026-03-04T02:00:00","modified":"2026-03-04T02:00:00","slug":"s","link":"https://example.com"}"#
        let post = try JSONDecoder().decode(WPPost.self, from: Data(json.utf8))
        let siteDay = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 4)))
        #expect(PostListRow.dateText(for: post) == siteDay.formatted(date: .abbreviated, time: .omitted))
    }

    @Test func aDraftWithWordPressesZeroDateShowsItsSiteDate() throws {
        let json = #"{"id":1,"type":"post","title":{"rendered":"T"},"content":{"rendered":""},"excerpt":{"rendered":""},"status":"draft","date":"2026-03-04T02:00:00","date_gmt":"0000-00-00T00:00:00","modified":"2026-03-04T02:00:00","slug":"s","link":"https://example.com"}"#
        let post = try JSONDecoder().decode(WPPost.self, from: Data(json.utf8))
        let siteDay = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 4)))
        #expect(PostListRow.dateText(for: post) == siteDay.formatted(date: .abbreviated, time: .omitted))
    }

    @Test func anISODateIsFormattedRatherThanTruncated() {
        let out = PostListRow.formattedDate("2026-03-04T09:00:00")
        #expect(out != "2026-03-04")
        #expect(out.contains("2026"))
    }
}

// 2026-12-09 #16 follow-up: a post's dates read in the site's zone, as in wp-admin, not the Mac's.
@Suite struct SiteTimeZoneDateTests {
    private let kolkata = TimeZone(identifier: "Asia/Kolkata")!
    private let newYork = TimeZone(identifier: "America/New_York")!
    private let gb = Locale(identifier: "en_GB")

    private func post(dateGmt: String, date: String) throws -> WPPost {
        let json = """
        {"id":1,"type":"post","title":{"rendered":"T"},"content":{"rendered":""},"excerpt":{"rendered":""},
         "status":"future","date":"\(date)","date_gmt":"\(dateGmt)",
         "modified":"\(date)","slug":"s","link":"https://example.com"}
        """
        return try JSONDecoder().decode(WPPost.self, from: Data(json.utf8))
    }

    @Test func theSidebarDateIsTheSitesDay() throws {
        // 20:00 UTC on 4 March is already 5 March in Kolkata and still 4 March in New York.
        let p = try post(dateGmt: "2026-03-04T20:00:00", date: "2026-03-05T01:30:00")
        #expect(PostListRow.dateText(for: p, timeZone: kolkata).contains("5"))
        #expect(PostListRow.dateText(for: p, timeZone: newYork).contains("4"))
    }

    @Test func aDateWithNoOffsetReadsAsTheSitesOwnWallTime() {
        #expect(PostListRow.formattedDate("2026-03-05T01:30:00", timeZone: newYork)
                == PostListRow.formattedDate("2026-03-05T01:30:00", timeZone: kolkata))
    }

    // The day a site wall time names, formatted as the row does, worked out without the parser under test.
    private func day(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, in zone: TimeZone) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let date = cal.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
        var style = Date.FormatStyle(date: .abbreviated, time: .omitted)
        style.timeZone = zone
        return date.formatted(style)
    }

    // Near midnight either side, so a wall time read in the Mac's zone and shown in the site's lands on
    // another day wherever the Mac is.
    @Test func aDateWithNoOffsetKeepsItsOwnDayInEveryZone() {
        for zone in [kolkata, newYork] {
            #expect(PostListRow.formattedDate("2026-03-05T23:30:00", timeZone: zone) == day(2026, 3, 5, 23, 30, in: zone))
            #expect(PostListRow.formattedDate("2026-03-05T00:30:00", timeZone: zone) == day(2026, 3, 5, 0, 30, in: zone))
        }
    }

    @Test func thePublishNowMessageGivesTheSitesClockTime() throws {
        // 20:00 UTC is 01:30 the next day in Kolkata and 15:00 in New York.
        let instant = PostSettings.parseWPDate("2026-03-04T20:00:00")!
        var style = Date.FormatStyle(date: .abbreviated, time: .shortened)
        style.timeZone = kolkata
        let kolkataMessage = PostEditorView.pastScheduleMessage(for: instant, timeZone: kolkata)
        #expect(kolkataMessage == "This time has already passed. WordPress will publish the post now, dated \(instant.formatted(style)).")
        #expect(kolkataMessage.contains("1:30"))
        #expect(!PostEditorView.pastScheduleMessage(for: instant, timeZone: newYork).contains("1:30"))
    }

    @Test func theScheduleAndPublishNowTextUseTheSitesTime() throws {
        let instant = PostSettings.parseWPDate("2026-03-04T20:00:00")!
        #expect(Masthead.scheduleDate(instant, locale: gb, timeZone: kolkata).contains("01:30"))
        #expect(Masthead.scheduleDate(instant, locale: gb, timeZone: newYork).contains("15:00"))
        #expect(PostEditorView.pastScheduleMessage(for: instant, timeZone: kolkata)
                != PostEditorView.pastScheduleMessage(for: instant, timeZone: newYork))
    }

    @Test func anOlderEditShowsTheSitesDay() {
        let now = PostSettings.parseWPDate("2026-10-31T12:00:00")!
        let edited = PostSettings.parseWPDate("2026-10-22T20:00:00")!
        #expect(Masthead.editedPhrase(edited, now: now, locale: gb, timeZone: kolkata) == "23 Oct")
        #expect(Masthead.editedPhrase(edited, now: now, locale: gb, timeZone: newYork) == "22 Oct")
    }

    @Test func theMediaUploadTimeIsTheSitesWallTime() {
        #expect(MediaDetailView.uploadedText("2026-03-05T01:30:00").contains("01:30")
                || MediaDetailView.uploadedText("2026-03-05T01:30:00").contains("1:30"))
    }
}
