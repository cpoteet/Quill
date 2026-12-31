import Foundation
import Testing
@testable import QuillKit

@Suite struct CalendarMonthTests {
    private func calendar(_ zone: String = "America/New_York", firstWeekday: Int = 1) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        calendar.timeZone = TimeZone(identifier: zone)!
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    private func date(_ calendar: Calendar, _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func theGridIncludesTheNeighbouringMonthsDays() {
        let cal = calendar()
        let month = CalendarMonth(containing: date(cal, 2026, 12, 30, 10, 15), calendar: cal)
        #expect(month.days.count == 42)
        #expect(month.days.first == date(cal, 2026, 11, 29))
        #expect(month.days.last == date(cal, 2027, 1, 9))
        #expect(!month.contains(date(cal, 2027, 1, 1)))
        #expect(month.contains(date(cal, 2026, 12, 31, 23, 59)))
    }

    @Test func theGridFollowsTheFirstDayOfTheWeek() {
        let cal = calendar(firstWeekday: 2)
        let month = CalendarMonth(containing: date(cal, 2026, 12, 30), calendar: cal)
        #expect(month.days.first == date(cal, 2026, 11, 30))
        #expect(month.weekdays.map(\.name).first == "Monday")
        #expect(month.weekdays.map(\.name).last == "Sunday")
    }

    @Test func aMonthStartingOnTheFirstWeekdayStartsInTheFirstCell() {
        let cal = calendar()
        #expect(CalendarMonth(containing: date(cal, 2026, 11, 12), calendar: cal).days.first == date(cal, 2026, 11, 1))
    }

    @Test func pagingCrossesTheYear() {
        let cal = calendar()
        let december = CalendarMonth(containing: date(cal, 2026, 12, 31), calendar: cal)
        #expect(december.advanced(by: 1) == CalendarMonth(containing: date(cal, 2027, 1, 1), calendar: cal))
        #expect(december.advanced(by: 1).advanced(by: -1) == december)
    }

    @Test func pickingADayInTheNextMonthKeepsTheTime() {
        let cal = calendar()
        let picked = CalendarMonth.move(date(cal, 2026, 12, 30, 10, 15), toDay: date(cal, 2027, 1, 1), calendar: cal)
        #expect(picked == date(cal, 2027, 1, 1, 10, 15))
    }

    @Test func daysAndTimeAreTheSitesNotTheMacs() {
        let kolkata = calendar("Asia/Kolkata")
        let lateInNewYork = date(calendar(), 2026, 12, 31, 16, 0)
        let month = CalendarMonth(containing: lateInNewYork, calendar: kolkata)
        #expect(month.contains(date(kolkata, 2027, 1, 1)))
        let picked = CalendarMonth.move(lateInNewYork, toDay: date(kolkata, 2027, 1, 5), calendar: kolkata)
        #expect(picked == date(kolkata, 2027, 1, 5, 2, 30))
    }

    @Test(arguments: ["Pacific/Auckland", "Asia/Kolkata", "UTC", "America/Los_Angeles"])
    func labelsNameTheSitesDays(zone: String) {
        let cal = calendar(zone)
        let month = CalendarMonth(containing: date(cal, 2027, 1, 1, 10, 15), calendar: cal)
        #expect(month.title == "January 2027")
        #expect(month.days.prefix(7).map(month.number(of:)) == ["27", "28", "29", "30", "31", "1", "2"])
        #expect(month.fullName(of: month.firstDay) == "Friday, January 1, 2027")
    }

    @Test func everyCellIsItsOwnDayAcrossAClockChange() {
        let cal = calendar()
        let days = CalendarMonth(containing: date(cal, 2027, 3, 10), calendar: cal).days
        #expect(Set(days.map { cal.dateComponents([.year, .month, .day], from: $0) }).count == 42)
        #expect(days.allSatisfy { cal.startOfDay(for: $0) == $0 })
    }
}
