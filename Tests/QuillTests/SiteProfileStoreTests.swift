import AppKit
import Foundation
import Testing
@testable import QuillKit

func makeSiteProfileStore() throws -> SiteProfileStore {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("QuillSiteProfileTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return SiteProfileStore(in: dir)
}

func tinyPNG() -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 2, pixelsHigh: 2, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    return rep.representation(using: .png, properties: [:])!
}

@Suite struct SiteProfileStoreTests {
    @Test func storesProfilesPerSiteKey() throws {
        let store = try makeSiteProfileStore()
        let profile = SiteProfile(name: "Siolon", iconURL: URL(string: "https://a.test/icon.png"), iconData: tinyPNG())
        try store.setProfile(profile, for: "a")
        #expect(store.profile(for: "a") == profile)
        #expect(store.profile(for: "b") == nil)
    }

    @Test func nilProfileRemovesTheEntry() throws {
        let store = try makeSiteProfileStore()
        try store.setProfile(SiteProfile(name: "Siolon"), for: "a")
        try store.setProfile(SiteProfile(name: "Other"), for: "b")
        try store.setProfile(nil, for: "a")
        #expect(store.profile(for: "a") == nil)
        #expect(store.profile(for: "b")?.name == "Other")
    }

    // 2026-12-09 #16: Post Settings shows the Publish Date in the site's timezone, as Gutenberg does.
    @Test func theSiteIndexGivesTheSiteTimeZone() throws {
        let named = try JSONDecoder().decode(WordPressClient.SiteIndex.self, from: Data(#"{"name":"S","timezone_string":"Asia/Kolkata","gmt_offset":5.5}"#.utf8))
        #expect(SiteProfile(timeZoneID: named.timezoneString, gmtOffsetSeconds: named.gmtOffsetSeconds).timeZone?.identifier == "Asia/Kolkata")
        let offset = try JSONDecoder().decode(WordPressClient.SiteIndex.self, from: Data(#"{"name":"S","timezone_string":"","gmt_offset":"-3.5"}"#.utf8))
        #expect(offset.gmtOffsetSeconds == -12600)
        #expect(SiteProfile(timeZoneID: "", gmtOffsetSeconds: offset.gmtOffsetSeconds).timeZone?.secondsFromGMT() == -12600)
        #expect(SiteProfile().timeZone == nil)
    }

    @Test func aProfileStoredBeforeTimeZonesStillLoads() throws {
        let old = try JSONDecoder().decode(SiteProfile.self, from: Data(#"{"name":"Old"}"#.utf8))
        #expect(old.name == "Old")
        #expect(old.timeZone == nil)
    }

    @Test func theSiteTimeNoteShowsOnlyWhenTheZonesDiffer() {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let kolkata = TimeZone(identifier: "Asia/Kolkata")!
        #expect(PostSettingsPanel.siteTimeNote(for: date, site: kolkata, mac: TimeZone(identifier: "America/New_York")!) == "Site time: Asia/Kolkata (GMT+5:30)")
        #expect(PostSettingsPanel.siteTimeNote(for: date, site: kolkata, mac: kolkata) == nil)
        #expect(PostSettingsPanel.siteTimeNote(for: date, site: nil) == nil)
    }

    @Test func theSiteTimeNoteWritesWholeHourNegativeAndUnnamedOffsets() {
        let date = Date(timeIntervalSince1970: 1_800_000_000)  // 15 Jan 2027: Berlin on GMT+1, New York on GMT-5
        let utc = TimeZone(identifier: "UTC")!
        #expect(PostSettingsPanel.siteTimeNote(for: date, site: TimeZone(identifier: "Europe/Berlin")!, mac: utc) == "Site time: Europe/Berlin (GMT+1)")
        #expect(PostSettingsPanel.siteTimeNote(for: date, site: TimeZone(identifier: "America/New_York")!, mac: utc) == "Site time: America/New_York (GMT-5)")
        // A site set to a plain UTC offset has no zone name to show.
        #expect(PostSettingsPanel.siteTimeNote(for: date, site: TimeZone(secondsFromGMT: -12600)!, mac: utc) == "Site time: GMT-3:30")
        #expect(PostSettingsPanel.siteTimeNote(for: date, site: TimeZone(secondsFromGMT: 19800)!, mac: utc) == "Site time: GMT+5:30")
    }

    // Same offset at that date is no difference worth a note, whatever the zones are called.
    @Test func theSiteTimeNoteComparesOffsetsAtTheDate() {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(PostSettingsPanel.siteTimeNote(for: date, site: TimeZone(identifier: "Europe/Paris")!, mac: TimeZone(identifier: "Europe/Berlin")!) == nil)
    }
}
