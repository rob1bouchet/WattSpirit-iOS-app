//
//  HeatmapView.swift
//  WattSpiritiOS
//

import SwiftUI

extension Color {
    static let energy = Color(red: 0.18, green: 0.64, blue: 0.31)
}

enum HeatmapLayout: CaseIterable, Identifiable {
    case hours, weeks, months

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .hours: "Hours"
        case .weeks: "Weeks"
        case .months: "Months"
        }
    }
}

struct HeatmapView: View {
    let days: [DayRecord]

    @Environment(\.colorScheme) private var colorScheme
    @State private var layout = HeatmapLayout.weeks
    @State private var selection: Cell?
    @State private var monthOffset = 0
    @State private var gridSize = CGSize.zero

    private let calendar = Calendar.current
    private let spacing: CGFloat = 3
    private let labelWidth: CGFloat = 30

    private struct Cell: Hashable {
        let title: String
        let kWh: Double
        /// 0 is a day without a full set of readings, 1 to 4 are the greens.
        let level: Int
        var number: Int?
    }

    private struct Summary: Identifiable {
        let id: Int
        let label: String
        let value: String
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Heat Map", selection: $layout) {
                ForEach(HeatmapLayout.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            header
            Group {
                switch layout {
                case .hours: hourGrid
                case .weeks: weekGrid
                case .months: monthGrid
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            legend
        }
        .onChange(of: layout) { selection = nil }
        .onChange(of: monthOffset) { selection = nil }
        .sensoryFeedback(.selection, trigger: selection) { _, new in new != nil }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(selection.map { EnergyFormatters.kWh($0.kWh) } ?? defaultTitle)
                    .font(.headline)
                Text(selection?.title ?? defaultSubtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if layout == .months {
                HStack(spacing: 0) {
                    Button { monthOffset -= 1 } label: {
                        Image(systemName: "chevron.left").frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .disabled(!hasDays(monthOffset - 1))
                    .accessibilityLabel("Previous Month")
                    Button { monthOffset += 1 } label: {
                        Image(systemName: "chevron.right").frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .disabled(monthOffset >= 0)
                    .accessibilityLabel("Next Month")
                }
                .buttonStyle(.borderless)
                .padding(.trailing, -12)
            }
        }
        .frame(minHeight: 44)
    }

    private var defaultTitle: String {
        switch layout {
        case .hours: String(localized: "Average Week")
        case .weeks: String(localized: "Last \(days.count) Days")
        case .months: EnergyFormatters.month(month(monthOffset))
        }
    }

    private var defaultSubtitle: String {
        layout == .hours ? String(localized: "Energy by hour") : String(localized: "Energy by day")
    }

    // MARK: - Grids

    private var hourGrid: some View {
        let grouped = Dictionary(grouping: days.filter(\.isComplete)) { weekdayIndex($0.day) }
        let averages = (0..<7).map { weekday in
            (0..<24).map { hour in EnergyAnalysis.mean((grouped[weekday] ?? []).map { $0.hourlyKWh[hour] }) }
        }
        let levels = Levels(averages.flatMap { $0 })
        let rows = averages.enumerated().map { weekday, hours in
            hours.enumerated().map { hour, kWh in
                Cell(title: "\(weekdays[weekday]), \(EnergyFormatters.hour(hour))", kWh: kWh, level: levels.level(kWh))
            }
        }
        let summaries = averages.enumerated().map { weekday, hours in
            let busiest = hours.indices.max { hours[$0] < hours[$1] } ?? 0
            return Summary(
                id: weekday,
                label: weekdays[weekday],
                value: String(localized: "\(EnergyFormatters.kWh(hours.reduce(0, +))), busiest at \(EnergyFormatters.hour(busiest))")
            )
        }
        return VStack(spacing: 4) {
            labelled(shortWeekdays) {
                cells(rows, height: 22).accessibilityChildren {
                    VStack { ForEach(summaries) { spoken($0) } }
                }
            }
            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { quarter in
                    Text(EnergyFormatters.hour(quarter * 6)).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.leading, labelWidth + spacing)
            .accessibilityHidden(true)
        }
    }

    private var weekGrid: some View {
        let byDay = Dictionary(uniqueKeysWithValues: days.map { ($0.day, $0) })
        let levels = Levels(days.filter(\.isComplete).map(\.totalKWh))
        let starts = weekStarts
        let weeks = starts.map { start in
            (0..<7).map { calendar.date(byAdding: .day, value: $0, to: start).flatMap { byDay[$0] } }
        }
        let rows = (0..<7).map { weekday in weeks.map { cell($0[weekday], levels: levels) } }
        let summaries = weeks.enumerated().map { index, week in
            Summary(
                id: index,
                label: String(localized: "Week of \(starts[index].formatted(.dateTime.day().month(.wide)))"),
                value: EnergyFormatters.kWh(week.compactMap { $0?.totalKWh }.reduce(0, +))
            )
        }
        return VStack(spacing: 4) {
            HStack(spacing: spacing) {
                ForEach(starts, id: \.self) { start in
                    Color.clear.frame(height: 14).overlay(alignment: .leading) {
                        if startsMonth(start, in: starts) {
                            Text(start.formatted(.dateTime.month(.abbreviated))).fixedSize()
                        }
                    }
                }
            }
            .padding(.leading, labelWidth + spacing)
            .accessibilityHidden(true)
            labelled(shortWeekdays.enumerated().map { $0.isMultiple(of: 2) ? $1 : "" }) {
                cells(rows, height: nil).accessibilityChildren {
                    HStack { ForEach(summaries) { spoken($0) } }
                }
            }
        }
    }

    private var monthGrid: some View {
        let first = month(monthOffset)
        let count = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        let lead = weekdayIndex(first)
        let byDay = Dictionary(uniqueKeysWithValues: days.map { ($0.day, $0) })
        let levels = Levels(days.filter(\.isComplete).map(\.totalKWh))
        let rows: [[Cell?]] = (0..<(lead + count + 6) / 7).map { row in
            (0..<7).map { column in
                let offset = row * 7 + column - lead
                guard (0..<count).contains(offset),
                      let date = calendar.date(byAdding: .day, value: offset, to: first) else { return nil }
                return cell(byDay[date], levels: levels, number: offset + 1)
                    ?? Cell(title: "", kWh: 0, level: -1, number: offset + 1)
            }
        }
        let summaries = rows.joined().enumerated().compactMap { index, cell in
            cell.flatMap { $0.level < 0 ? nil : Summary(id: index, label: $0.title, value: EnergyFormatters.kWh($0.kWh)) }
        }
        return VStack(spacing: 6) {
            HStack(spacing: spacing) {
                ForEach(0..<7, id: \.self) { index in
                    Text(calendar.veryShortStandaloneWeekdaySymbols[(index + calendar.firstWeekday - 1) % 7])
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            cells(rows, height: 38).accessibilityChildren {
                VStack { ForEach(summaries) { spoken($0) } }
            }
        }
    }

    private var legend: some View {
        HStack(spacing: spacing) {
            Spacer()
            Text("Less").padding(.trailing, 3)
            ForEach(1..<5, id: \.self) { level in
                RoundedRectangle(cornerRadius: 2.5).fill(color(level)).frame(width: 11, height: 11)
            }
            Text("More").padding(.leading, 3)
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    // MARK: - Pieces

    private func labelled(_ labels: [String], @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: spacing) {
            VStack(alignment: .leading, spacing: spacing) {
                ForEach(labels.indices, id: \.self) { index in
                    Text(labels[index]).lineLimit(1).minimumScaleFactor(0.7).frame(maxHeight: .infinity)
                }
            }
            .frame(width: labelWidth, alignment: .leading)
            .accessibilityHidden(true)
            content()
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func spoken(_ summary: Summary) -> some View {
        Rectangle().accessibilityLabel(summary.label).accessibilityValue(summary.value)
    }

    private func cell(_ record: DayRecord?, levels: Levels, number: Int? = nil) -> Cell? {
        guard let record else { return nil }
        let date = EnergyFormatters.longDate(record.day)
        return Cell(
            title: record.isComplete ? date : String(localized: "\(date), partial"),
            kWh: record.totalKWh,
            level: record.isComplete ? levels.level(record.totalKWh) : 0,
            number: number
        )
    }

    /// The squares are too small to hit one by one, so the grid handles touch as a whole.
    private func cells(_ rows: [[Cell?]], height: CGFloat?) -> some View {
        VStack(spacing: spacing) {
            ForEach(rows.indices, id: \.self) { row in
                HStack(spacing: spacing) {
                    ForEach(rows[row].indices, id: \.self) { column in
                        if let height {
                            square(rows[row][column]).frame(height: height)
                        } else {
                            square(rows[row][column]).aspectRatio(1, contentMode: .fit)
                        }
                    }
                }
            }
        }
        .contentShape(.rect)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { gridSize = $0 }
        .onTapGesture { location in
            let tapped = cell(at: location, in: rows)
            selection = tapped == selection ? nil : tapped
        }
        .gesture(HoldAndDragGesture { location in
            if let touched = cell(at: location, in: rows) { selection = touched }
        })
    }

    private func cell(at location: CGPoint, in rows: [[Cell?]]) -> Cell? {
        guard gridSize.width > 0, gridSize.height > 0, let columns = rows.first?.count else { return nil }
        let row = Int(location.y / gridSize.height * CGFloat(rows.count))
        let column = Int(location.x / gridSize.width * CGFloat(columns))
        let cell = rows[min(max(row, 0), rows.count - 1)][min(max(column, 0), columns - 1)]
        return cell.flatMap { $0.level < 0 ? nil : $0 }
    }

    @ViewBuilder
    private func square(_ cell: Cell?) -> some View {
        let shape = RoundedRectangle(cornerRadius: cell?.number == nil ? 3 : 7, style: .continuous)
        if let cell {
            shape
                .fill(cell.level < 0 ? .clear : color(cell.level))
                .overlay {
                    if let number = cell.number {
                        Text(number.formatted()).font(.footnote).foregroundStyle(numberColor(cell.level))
                    }
                }
                .overlay {
                    if selection == cell { shape.strokeBorder(Color.primary, lineWidth: 2) }
                }
        } else {
            Color.clear
        }
    }

    private func color(_ level: Int) -> Color {
        let light: [UInt32] = [0xE5E5EA, 0x9BE9A8, 0x40C463, 0x30A14E, 0x216E39]
        let dark: [UInt32] = [0x3A3A3C, 0x0E4429, 0x14602F, 0x1F7F3D, 0x2EA34F]
        let hex = (colorScheme == .dark ? dark : light)[level]
        return Color(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    private func numberColor(_ level: Int) -> Color {
        switch level {
        case ..<0: .secondary
        case 4: colorScheme == .dark ? .black : .white
        default: colorScheme == .dark ? .white : .black
        }
    }

    // MARK: - Dates

    private var weekdays: [String] { fromFirstWeekday(calendar.standaloneWeekdaySymbols).map(\.localizedCapitalized) }
    private var shortWeekdays: [String] { fromFirstWeekday(calendar.shortStandaloneWeekdaySymbols) }

    private func fromFirstWeekday(_ symbols: [String]) -> [String] {
        (0..<7).map { symbols[($0 + calendar.firstWeekday - 1) % 7] }
    }

    private func weekdayIndex(_ date: Date) -> Int {
        (calendar.component(.weekday, from: date) - calendar.firstWeekday + 7) % 7
    }

    /// Always the full window, so a new account gets small squares rather than a few huge ones.
    private var weekStarts: [Date] {
        let today = calendar.startOfDay(for: .now)
        guard let first = calendar.date(byAdding: .day, value: 1 - ConsumptionStore.trendDays, to: today),
              var start = calendar.dateInterval(of: .weekOfYear, for: first)?.start else { return [] }
        var result: [Date] = []
        while start <= today {
            result.append(start)
            guard let next = calendar.date(byAdding: .day, value: 7, to: start) else { break }
            start = next
        }
        return result
    }

    private func startsMonth(_ start: Date, in starts: [Date]) -> Bool {
        guard let index = starts.firstIndex(of: start), index > 0 else { return false }
        return !calendar.isDate(start, equalTo: starts[index - 1], toGranularity: .month)
    }

    private func month(_ offset: Int) -> Date {
        let current = calendar.dateInterval(of: .month, for: .now)?.start ?? .now
        return calendar.date(byAdding: .month, value: offset, to: current) ?? current
    }

    private func hasDays(_ offset: Int) -> Bool {
        let target = month(offset)
        return days.contains { calendar.isDate($0.day, equalTo: target, toGranularity: .month) }
    }

    /// Splits values into quarters, as GitHub does, so one extreme day doesn't wash out the rest.
    private struct Levels {
        let cuts: [Double]

        init(_ values: [Double]) {
            let sorted = values.sorted()
            cuts = [0.25, 0.5, 0.75].map { EnergyAnalysis.percentile(sorted, $0) }
        }

        func level(_ value: Double) -> Int {
            value <= 0 ? 0 : 1 + cuts.filter { value > $0 }.count
        }
    }
}

/// Scrubs after a short hold, so a normal swipe still scrolls the list.
private struct HoldAndDragGesture: UIGestureRecognizerRepresentable {
    let onMove: (CGPoint) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0.15
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        guard recognizer.state == .began || recognizer.state == .changed else { return }
        onMove(context.converter.localLocation)
    }
}
