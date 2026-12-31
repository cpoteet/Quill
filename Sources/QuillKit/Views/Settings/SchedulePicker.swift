import AppKit
import SwiftUI

/// Six weeks of days around one month, in the calendar's own time zone.
struct CalendarMonth: Equatable {
    struct Weekday {
        let name: String
        let initial: String
    }

    let calendar: Calendar
    let firstDay: Date

    init(containing date: Date, calendar: Calendar) {
        self.calendar = calendar
        firstDay = calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    var days: [Date] {
        let leading = (calendar.component(.weekday, from: firstDay) - calendar.firstWeekday + 7) % 7
        return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0 - leading, to: firstDay) }
    }

    var weekdays: [Weekday] {
        let names = calendar.standaloneWeekdaySymbols
        let initials = calendar.veryShortStandaloneWeekdaySymbols
        return names.indices.map {
            let index = ($0 + calendar.firstWeekday - 1) % names.count
            return Weekday(name: names[index], initial: initials[index])
        }
    }

    // Strings, because `Text(_:format:)` swaps the style's time zone for the environment's.
    var title: String { firstDay.formatted(format.month(.wide).year()) }

    func number(of day: Date) -> String { day.formatted(format.day()) }

    func fullName(of day: Date) -> String {
        day.formatted(format.weekday(.wide).month(.wide).day().year())
    }

    private var format: Date.FormatStyle {
        Date.FormatStyle(locale: calendar.locale ?? .current, calendar: calendar, timeZone: calendar.timeZone)
    }

    func contains(_ date: Date) -> Bool {
        calendar.isDate(date, equalTo: firstDay, toGranularity: .month)
    }

    func advanced(by months: Int) -> CalendarMonth {
        CalendarMonth(containing: calendar.date(byAdding: .month, value: months, to: firstDay) ?? firstDay, calendar: calendar)
    }

    static func move(_ date: Date, toDay day: Date, calendar: Calendar) -> Date {
        var parts = calendar.dateComponents([.era, .year, .month, .day], from: day)
        let time = calendar.dateComponents([.hour, .minute, .second], from: date)
        parts.hour = time.hour
        parts.minute = time.minute
        parts.second = time.second
        return calendar.date(from: parts) ?? date
    }
}

/// The publish date and time, shown and edited in `timeZone`.
struct SchedulePicker: View {
    @Binding var date: Date
    let timeZone: TimeZone

    @State private var isShowingCalendar = false

    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        return calendar
    }

    var body: some View {
        HStack(spacing: 8) {
            DateField(date: $date, calendar: calendar) { isShowingCalendar = true }
                .fixedSize()
                .popover(isPresented: $isShowingCalendar, arrowEdge: .bottom) {
                    MonthCalendar(date: $date, calendar: calendar) { isShowingCalendar = false }
                }
            DatePicker("Publish time", selection: $date, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .environment(\.timeZone, timeZone)
        }
    }
}

struct MonthCalendar: View {
    @Binding var date: Date
    let calendar: Calendar
    let close: () -> Void

    @State private var month: CalendarMonth
    @State private var hoveredDay: Date?
    @FocusState private var isFocused: Bool
    @Environment(\.layoutDirection) private var layoutDirection

    init(date: Binding<Date>, calendar: Calendar, close: @escaping () -> Void) {
        _date = date
        self.calendar = calendar
        self.close = close
        _month = State(initialValue: CalendarMonth(containing: date.wrappedValue, calendar: calendar))
    }

    private let columns = Array(repeating: GridItem(.fixed(34), spacing: 2), count: 7)

    var body: some View {
        VStack(spacing: 10) {
            header
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(month.weekdays, id: \.name) { weekday in
                    Text(weekday.initial)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .frame(height: 20)
                        .accessibilityLabel(weekday.name)
                }
                ForEach(month.days, id: \.self) { dayButton($0) }
            }
        }
        .padding(14)
        .fixedSize()
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear { isFocused = true }
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow, .pageUp, .pageDown, .return, .escape]) { press in
            handle(press.key)
            return .handled
        }
    }

    private var header: some View {
        HStack(spacing: 2) {
            Text(month.title)
                .font(.headline)
                .padding(.leading, 9)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Today") { month = CalendarMonth(containing: Date(), calendar: calendar) }
                .font(.callout)
                .padding(.trailing, 4)
                .help("Show this month")
            pageButton("chevron.backward", "Previous Month", by: -1)
            pageButton("chevron.forward", "Next Month", by: 1)
        }
        .buttonStyle(.borderless)
        .focusable(false)
    }

    private func pageButton(_ symbol: String, _ label: String, by months: Int) -> some View {
        Button { month = month.advanced(by: months) } label: {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .help(label)
        .accessibilityLabel(label)
    }

    private func dayButton(_ day: Date) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: date)
        let isToday = calendar.isDateInToday(day)
        let shape = RoundedRectangle(cornerRadius: 7)
        return Button { pick(day) } label: {
            Text(month.number(of: day))
                .font(.body.weight(isSelected || isToday ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle(month.contains(day) || isSelected ? .primary : .secondary)
                .frame(width: 34, height: 30)
                .background {
                    if isSelected {
                        shape.fill(Color.amberWash(.strong))
                        shape.strokeBorder(Color.accentLine)
                    } else if hoveredDay == day {
                        shape.fill(Color.primary.opacity(0.08))
                    }
                }
                .overlay(alignment: .bottom) {
                    if isToday {
                        Circle().fill(Color.accentLine).frame(width: 4, height: 4).padding(.bottom, 3)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover { inside in
            if inside { hoveredDay = day } else if hoveredDay == day { hoveredDay = nil }
        }
        .accessibilityLabel(month.fullName(of: day))
        .accessibilityValue(isToday ? "Today" : "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func pick(_ day: Date) {
        date = CalendarMonth.move(date, toDay: day, calendar: calendar)
        month = CalendarMonth(containing: day, calendar: calendar)
    }

    private func step(_ unit: Calendar.Component, _ amount: Int) {
        if let day = calendar.date(byAdding: unit, value: amount, to: date) { pick(day) }
    }

    private func handle(_ key: KeyEquivalent) {
        let forward = layoutDirection == .rightToLeft ? -1 : 1
        switch key {
        case .leftArrow: step(.day, -forward)
        case .rightArrow: step(.day, forward)
        case .upArrow: step(.day, -7)
        case .downArrow: step(.day, 7)
        case .pageUp: step(.month, -1)
        case .pageDown: step(.month, 1)
        default: close()
        }
    }
}

/// AppKit's date field without its own calendar, which SwiftUI's `DatePicker` can't turn off: `docs/platform-workarounds.md`.
private struct DateField: NSViewRepresentable {
    @Binding var date: Date
    let calendar: Calendar
    let onClick: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> ClickableDatePicker {
        let picker = ClickableDatePicker()
        picker.datePickerStyle = .textField
        picker.datePickerElements = .yearMonthDay
        picker.presentsCalendarOverlay = false
        picker.target = context.coordinator
        picker.action = #selector(Coordinator.changed(_:))
        picker.setAccessibilityLabel("Publish date")
        updateNSView(picker, context: context)
        return picker
    }

    func updateNSView(_ picker: ClickableDatePicker, context: Context) {
        context.coordinator.onChange = { date = $0 }
        picker.onClick = onClick
        picker.calendar = calendar
        picker.timeZone = calendar.timeZone
        if picker.dateValue != date { picker.dateValue = date }
    }

    @MainActor final class Coordinator: NSObject {
        var onChange: ((Date) -> Void)?

        @objc func changed(_ sender: NSDatePicker) { onChange?(sender.dateValue) }
    }

    final class ClickableDatePicker: NSDatePicker {
        var onClick: (() -> Void)?

        override func mouseDown(with event: NSEvent) {
            super.mouseDown(with: event)
            onClick?()
        }
    }
}
