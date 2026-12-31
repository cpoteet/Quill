import Foundation
import Testing
@testable import QuillKit

@Suite struct TimeOfDayTests {
    private func calendar(_ locale: String = "en_US", zone: String = "America/New_York") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: locale)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private func date(_ calendar: Calendar, _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func parse(_ text: String, from current: TimeOfDay = TimeOfDay(hour: 15, minute: 30), _ locale: String = "en_US") -> TimeOfDay? {
        TimeOfDay.parse(text, from: current, calendar: calendar(locale))
    }

    @Test(arguments: [
        ("9", 9, 0), ("7", 7, 0), ("12", 12, 0), ("1", 13, 0), ("6:45", 18, 45),
        ("930", 9, 30), ("930p", 21, 30), ("9:30 PM", 21, 30), ("9 p.m.", 21, 0), ("9.30am", 9, 30),
        ("12am", 0, 0), ("12 pm", 12, 0), ("21:00", 21, 0), ("2130", 21, 30), ("0:15", 0, 15), ("0415", 4, 15),
    ])
    func readsTypedTimes(text: String, hour: Int, minute: Int) {
        #expect(parse(text) == TimeOfDay(hour: hour, minute: minute))
    }

    @Test(arguments: ["", "pm", "9:3", "25", "24:00", "9:60", "12345", "1:2:3", "9 today", ":15", "-1"])
    func rejectsWhatIsNotATime(text: String) {
        #expect(parse(text) == nil)
    }

    @Test func retypingTheMinutesKeepsTheHalfOfTheDay() {
        #expect(parse("8:15", from: TimeOfDay(hour: 20, minute: 0)) == TimeOfDay(hour: 20, minute: 15))
        #expect(parse("3:15", from: TimeOfDay(hour: 3, minute: 0)) == TimeOfDay(hour: 3, minute: 15))
    }

    @Test func aTwentyFourHourClockReadsHoursAsWritten() {
        #expect(parse("3", "de_DE") == TimeOfDay(hour: 3, minute: 0))
        #expect(parse("9p", "de_DE") == TimeOfDay(hour: 21, minute: 0))
    }

    @Test(arguments: ["en_US", "en_GB", "de_DE", "fr_CA", "ja_JP", "zh_TW", "ar_EG", "hi_IN", "bg_BG", "ko_KR", "es_US"])
    func readsItsOwnLabels(locale: String) {
        let cal = calendar(locale)
        for time in TimeOfDay.halfHours {
            let label = time.label(calendar: cal)
            #expect(TimeOfDay.parse(label, from: TimeOfDay(hour: 15, minute: 30), calendar: cal) == time, "\(label)")
        }
    }

    @Test func settingATimeKeepsTheSitesDay() {
        let kolkata = calendar(zone: "Asia/Kolkata")
        let day = date(kolkata, 2027, 1, 5, 2, 30)
        #expect(TimeOfDay(hour: 21, minute: 0).on(day, calendar: kolkata) == date(kolkata, 2027, 1, 5, 21, 0))
    }

    @Test func aTimeTheClockChangeSkipsIsNotOffered() {
        let cal = calendar()
        let spring = date(cal, 2027, 3, 14, 9)
        #expect(TimeOfDay(hour: 2, minute: 30).on(spring, calendar: cal) == nil)
        #expect(TimeOfDay.halfHours(on: spring, calendar: cal).count == 46)
        #expect(TimeOfDay.halfHours(on: date(cal, 2027, 11, 7, 9), calendar: cal).count == 48)
    }

    @Test func steppingGoesToTheNextHalfHourAndStopsAtTheEndsOfTheDay() {
        let cal = calendar()
        let times = TimeOfDay.halfHours(on: date(cal, 2027, 1, 5), calendar: cal)
        #expect(TimeOfDay(hour: 10, minute: 17).next(in: times) == TimeOfDay(hour: 10, minute: 30))
        #expect(TimeOfDay(hour: 10, minute: 17).previous(in: times) == TimeOfDay(hour: 10, minute: 0))
        #expect(TimeOfDay(hour: 10, minute: 30).next(in: times) == TimeOfDay(hour: 11, minute: 0))
        #expect(TimeOfDay(hour: 23, minute: 30).next(in: times) == nil)
        #expect(TimeOfDay(hour: 0, minute: 0).previous(in: times) == nil)
    }

    @Test(arguments: ["America/New_York", "Asia/Kolkata", "Asia/Kathmandu"])
    func schedulingStartsOnAHalfHourAtLeastAnHourAway(zone: String) {
        let cal = calendar(zone: zone)
        let ragged = date(cal, 2026, 12, 31, 14, 9).addingTimeInterval(12)
        #expect(PostSettings.suggestedPublishDate(now: ragged, timeZone: cal.timeZone) == date(cal, 2026, 12, 31, 15, 30))
        let round = date(cal, 2026, 12, 31, 14, 0)
        #expect(PostSettings.suggestedPublishDate(now: round, timeZone: cal.timeZone) == date(cal, 2026, 12, 31, 15, 0))
    }
}
