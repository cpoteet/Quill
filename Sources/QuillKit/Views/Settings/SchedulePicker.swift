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

    private var format: Date.FormatStyle { calendar.formatStyle }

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

extension Calendar {
    fileprivate var formatStyle: Date.FormatStyle {
        Date.FormatStyle(locale: locale ?? .current, calendar: self, timeZone: timeZone)
    }
}

struct TimeOfDay: Hashable {
    let hour: Int
    let minute: Int

    init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }

    init(of date: Date, calendar: Calendar) {
        self.init(hour: calendar.component(.hour, from: date), minute: calendar.component(.minute, from: date))
    }

    static let halfHours = (0..<48).map { TimeOfDay(hour: $0 / 2, minute: $0 % 2 * 30) }

    static func halfHours(on day: Date, calendar: Calendar) -> [TimeOfDay] {
        halfHours.filter { $0.on(day, calendar: calendar) != nil }
    }

    private var minutes: Int { hour * 60 + minute }

    func next(in times: [TimeOfDay]) -> TimeOfDay? { times.first { $0.minutes > minutes } }

    func previous(in times: [TimeOfDay]) -> TimeOfDay? { times.last { $0.minutes < minutes } }

    /// Nil when that day's clock change skips this time.
    func on(_ day: Date, calendar: Calendar) -> Date? {
        var parts = calendar.dateComponents([.era, .year, .month, .day], from: day)
        parts.hour = hour
        parts.minute = minute
        guard let date = calendar.date(from: parts), TimeOfDay(of: date, calendar: calendar) == self else { return nil }
        return date
    }

    func label(calendar: Calendar) -> String {
        var utc = calendar
        utc.timeZone = .gmt
        return Date(timeIntervalSinceReferenceDate: Double(minutes) * 60).formatted(utc.formatStyle.hour().minute())
    }

    /// Reads "9", "930p" or "21:00". With no AM or PM, the hour of `current` keeps its half of the day and any other falls between 7 AM and 6:59 PM.
    static func parse(_ text: String, from current: TimeOfDay, calendar: Calendar) -> TimeOfDay? {
        guard let first = text.first(where: { !$0.isWhitespace }), !first.isPunctuation, !first.isSymbol else { return nil }
        let numbers = text.split { $0.wholeNumberValue == nil }.map { $0.compactMap(\.wholeNumberValue) }
        let hourDigits: [Int], minuteDigits: [Int]
        switch numbers.map(\.count) {
        case [1], [2]: (hourDigits, minuteDigits) = (numbers[0], [0, 0])
        case [3], [4]: (hourDigits, minuteDigits) = (numbers[0].dropLast(2), numbers[0].suffix(2))
        case [1, 2], [2, 2]: (hourDigits, minuteDigits) = (numbers[0], numbers[1])
        default: return nil
        }
        let hour = hourDigits.reduce(0) { $0 * 10 + $1 }
        let minute = minuteDigits.reduce(0) { $0 * 10 + $1 }
        guard hour < 24, minute < 60 else { return nil }

        let morning = TimeOfDay(hour: hour % 12, minute: minute)
        let evening = TimeOfDay(hour: hour % 12 + 12, minute: minute)
        let written = TimeOfDay(hour: hour, minute: minute)
        let letters = letters(in: text)
        let morningLetters = Self.letters(in: morning.label(calendar: calendar))
        let eveningLetters = Self.letters(in: evening.label(calendar: calendar))
        let isTwelveHour = morningLetters != eveningLetters

        if letters.isEmpty || (!isTwelveHour && letters == morningLetters) {
            if !isTwelveHour || hour > 12 || hourDigits.first == 0 { return written }
            if hour % 12 == current.hour % 12 { return current.hour < 12 ? morning : evening }
            return hour % 12 < 7 ? evening : morning
        }
        if ["p", "pm", Self.letters(in: calendar.pmSymbol)].contains(letters) || (isTwelveHour && letters == eveningLetters) {
            return evening
        }
        if ["a", "am", Self.letters(in: calendar.amSymbol)].contains(letters) || (isTwelveHour && letters == morningLetters) {
            return hour > 12 ? nil : morning
        }
        return nil
    }

    private static func letters(in text: String) -> String { text.lowercased().filter(\.isLetter) }
}

/// The publish date and time, shown and edited in `timeZone`.
struct SchedulePicker: View {
    @Binding var date: Date
    let timeZone: TimeZone

    @State private var isOpen = false

    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        return calendar
    }

    private var shortSummary: String { date.formatted(summaryFormat) }
    private var summary: String { date.formatted(summaryFormat.weekday(.abbreviated)) }

    private var summaryFormat: Date.FormatStyle {
        calendar.formatStyle.month(.abbreviated).day().year().hour().minute()
    }

    var body: some View {
        Button { isOpen.toggle() } label: {
            HStack(spacing: 6) {
                ViewThatFits(in: .horizontal) {
                    Text(summary)
                    Text(shortSummary)
                }
                .monospacedDigit()
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "calendar").foregroundStyle(.secondary)
            }
        }
        .help("Change the publish date and time")
        .accessibilityLabel("Publish date and time")
        .accessibilityValue(summary)
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            HStack(spacing: 0) {
                MonthCalendar(date: $date, calendar: calendar) { isOpen = false }
                Divider()
                TimeColumn(date: $date, calendar: calendar) { isOpen = false }
            }
            .fixedSize()
        }
    }
}

private struct TimeColumn: View {
    @Binding var date: Date
    let calendar: Calendar
    let close: () -> Void

    @State private var text: String
    @State private var timeBeforeTyping: TimeOfDay
    @State private var timeSetByTyping: TimeOfDay?
    @State private var hoveredTime: TimeOfDay?
    @FocusState private var isFieldFocused: Bool

    init(date: Binding<Date>, calendar: Calendar, close: @escaping () -> Void) {
        _date = date
        self.calendar = calendar
        self.close = close
        let time = TimeOfDay(of: date.wrappedValue, calendar: calendar)
        _text = State(initialValue: time.label(calendar: calendar))
        _timeBeforeTyping = State(initialValue: time)
    }

    private var time: TimeOfDay { TimeOfDay(of: date, calendar: calendar) }
    private var times: [TimeOfDay] { TimeOfDay.halfHours(on: date, calendar: calendar) }
    private var typedTime: TimeOfDay? { TimeOfDay.parse(text, from: timeBeforeTyping, calendar: calendar) }

    var body: some View {
        VStack(spacing: 8) {
            TextField("Time", text: $text)
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .focused($isFieldFocused)
                .accessibilityLabel("Publish time")
                .onChange(of: text) {
                    guard isFieldFocused, let typedTime, typedTime.on(date, calendar: calendar) != nil else { return }
                    set(typedTime)
                    timeSetByTyping = typedTime
                }
                .onChange(of: isFieldFocused) { finishTyping() }
                .onDisappear { finishTyping() }
                .onSubmit { if typedTime == time { close() } else { finishTyping() } }
                .onKeyPress(keys: [.upArrow, .downArrow, .escape]) { press in
                    switch press.key {
                    case .upArrow: time.previous(in: times).map(set)
                    case .downArrow: time.next(in: times).map(set)
                    default: close()
                    }
                    return .handled
                }
                .padding(.horizontal, 10)
            list
        }
        .padding(.top, 14)
        .frame(width: 116)
        .onChange(of: time) { if !isFieldFocused || typedTime != time { showTime() } }
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 1) {
                    ForEach(times, id: \.self) { timeButton($0) }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
            .frame(minHeight: 0, idealHeight: 0, maxHeight: .infinity)
            .onAppear { proxy.scrollTo(nearestTime, anchor: .center) }
            .onChange(of: time) { proxy.scrollTo(nearestTime) }
        }
    }

    // Not optional: `scrollTo` never matches an optional to a row's ID.
    private var nearestTime: TimeOfDay {
        times.contains(time) ? time : time.previous(in: times) ?? time
    }

    private func timeButton(_ slot: TimeOfDay) -> some View {
        let isSelected = slot == time
        let shape = RoundedRectangle(cornerRadius: 7)
        return Button { set(slot) } label: {
            Text(slot.label(calendar: calendar))
                .fontWeight(isSelected ? .semibold : .regular)
                .monospacedDigit()
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 26)
                .background {
                    if isSelected {
                        shape.fill(Color.amberWash(.strong))
                        shape.strokeBorder(Color.accentLine)
                    } else if hoveredTime == slot {
                        shape.fill(Color.primary.opacity(0.08))
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover { inside in
            if inside { hoveredTime = slot } else if hoveredTime == slot { hoveredTime = nil }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func set(_ newTime: TimeOfDay) {
        guard newTime != time, let newDate = newTime.on(date, calendar: calendar) else { return }
        date = newDate
    }

    // A closed popover disappears about half a second late, when `date` may be another post's.
    private func finishTyping() {
        if typedTime != time, timeSetByTyping == time { set(timeBeforeTyping) }
        showTime()
    }

    private func showTime() {
        text = time.label(calendar: calendar)
        timeBeforeTyping = time
        timeSetByTyping = nil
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
        return Button {
            isFocused = true
            pick(day)
        } label: {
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
