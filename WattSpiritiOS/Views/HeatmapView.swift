//
//  HeatmapView.swift
//  WattSpiritiOS
//

import SwiftUI

extension Color {
    static let energy = Color(red: 0.18, green: 0.64, blue: 0.31)
}

enum HeatmapLayout: String, CaseIterable, Identifiable {
    case day = "Day"
    case week = "Week"
    case month = "Month"
    var id: String { rawValue }
}

struct HeatmapView: View {
    let days: [DayRecord]
    let layout: HeatmapLayout

    @Environment(\.colorScheme) private var colorScheme
    @State private var selection: Cell?
    @State private var monthOffset = 0

    private let calendar = Calendar.current
    private let spacing: CGFloat = 3

    struct Cell: Hashable {
        let title: String
        let kWh: Double
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            switch layout {
            case .day: hourGrid
            case .week: weekGrid
            case .month: monthGrid
            }
            legend
        }
        .onChange(of: layout) { selection = nil }
        .onChange(of: monthOffset) { selection = nil }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(selection.map { EnergyFormatters.kWh($0.kWh) } ?? defaultTitle)
                    .font(.headline)
                Text(selection?.title ?? defaultSubtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if layout == .month {
                Button { monthOffset -= 1 } label: { Image(systemName: "chevron.left") }
                    .disabled(!hasDays(monthOffset - 1))
                    .accessibilityLabel("Previous Month")
                Button { monthOffset += 1 } label: { Image(systemName: "chevron.right") }
                    .disabled(monthOffset >= 0)
                    .accessibilityLabel("Next Month")
                    .padding(.leading, 16)
            }
        }
        .buttonStyle(.borderless)
    }

    private var defaultTitle: String {
        switch layout {
        case .day: "Average Day"
        case .week: "Last \(days.count) Days"
        case .month: month(monthOffset).formatted(.dateTime.month(.wide).year())
        }
    }

    private var defaultSubtitle: String {
        layout == .day ? "Energy by hour" : "Energy by day"
    }

    // MARK: - Grids

    private var hourGrid: some View {
        let grouped = Dictionary(grouping: days.filter(\.isComplete)) { weekdayIndex($0.day) }
        let averages = (0..<7).map { weekday in
            (0..<24).map { hour in EnergyAnalysis.mean((grouped[weekday] ?? []).map { $0.hourlyKWh[hour] }) }
        }
        let levels = Levels(averages.flatMap { $0 })
        return VStack(spacing: spacing) {
            ForEach(0..<7, id: \.self) { weekday in
                row(label: weekdaySymbols[weekday]) {
                    ForEach(0..<24, id: \.self) { hour in
                        square(
                            Cell(title: "\(weekdaySymbols[weekday]), \(EnergyFormatters.hour(hour))", kWh: averages[weekday][hour]),
                            level: levels.level(averages[weekday][hour])
                        )
                        .frame(height: 22)
                    }
                }
            }
            row(label: "") {
                ForEach(0..<4, id: \.self) { quarter in
                    Text(EnergyFormatters.hour(quarter * 6))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    private var weekGrid: some View {
        let byDay = Dictionary(uniqueKeysWithValues: days.map { ($0.day, $0) })
        let levels = Levels(days.filter(\.isComplete).map(\.totalKWh))
        let starts = weekStarts
        return VStack(spacing: spacing) {
            row(label: "") {
                ForEach(starts, id: \.self) { start in
                    Color.clear
                        .frame(height: 14)
                        .overlay(alignment: .leading) {
                            if startsMonth(start, in: starts) {
                                Text(start.formatted(.dateTime.month(.abbreviated))).fixedSize()
                            }
                        }
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)

            ForEach(0..<7, id: \.self) { weekday in
                row(label: weekday.isMultiple(of: 2) ? weekdaySymbols[weekday] : "") {
                    ForEach(starts, id: \.self) { start in
                        let date = calendar.date(byAdding: .day, value: weekday, to: start) ?? start
                        daySquare(byDay[date], levels: levels)
                            .aspectRatio(1, contentMode: .fit)
                    }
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
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
            ForEach(0..<7, id: \.self) { index in
                Text(weekdaySymbols[index])
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            ForEach(-lead..<count, id: \.self) { offset in
                if offset < 0 {
                    Color.clear
                } else {
                    let date = calendar.date(byAdding: .day, value: offset, to: first) ?? first
                    let level = byDay[date].map { levels.level($0.totalKWh) }
                    daySquare(byDay[date], levels: levels)
                        .frame(height: 36)
                        .overlay {
                            Text("\(offset + 1)")
                                .font(.caption)
                                .foregroundStyle(numberColor(level))
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                }
            }
        }
    }

    private var legend: some View {
        HStack(spacing: spacing) {
            Spacer()
            Text("Less").padding(.trailing, 3)
            ForEach(0..<5, id: \.self) { level in
                RoundedRectangle(cornerRadius: 2.5).fill(color(level)).frame(width: 11, height: 11)
            }
            Text("More").padding(.leading, 3)
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    // MARK: - Pieces

    private func row(label: String, @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: spacing) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .leading)
            content()
        }
    }

    @ViewBuilder
    private func daySquare(_ record: DayRecord?, levels: Levels) -> some View {
        if let record {
            let date = record.day.formatted(.dateTime.weekday(.wide).day().month(.wide))
            square(
                Cell(title: record.isComplete ? date : "\(date), partial", kWh: record.totalKWh),
                level: levels.level(record.totalKWh)
            )
        } else {
            Color.clear
        }
    }

    private func square(_ cell: Cell, level: Int) -> some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(color(level))
            .overlay {
                if selection == cell {
                    RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(.primary, lineWidth: 1.5)
                }
            }
            .contentShape(.rect)
            .onTapGesture { selection = selection == cell ? nil : cell }
            .accessibilityElement()
            .accessibilityLabel(cell.title)
            .accessibilityValue(EnergyFormatters.kWh(cell.kWh))
            .accessibilityAddTraits(.isButton)
    }

    private func color(_ level: Int) -> Color {
        let light: [UInt32] = [0xEBEDF0, 0x9BE9A8, 0x40C463, 0x30A14E, 0x216E39]
        let dark: [UInt32] = [0x2C2C2E, 0x0E4429, 0x006D32, 0x26A641, 0x39D353]
        let hex = (colorScheme == .dark ? dark : light)[level]
        return Color(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    private func numberColor(_ level: Int?) -> Color {
        guard let level else { return .secondary }
        if colorScheme == .dark { return level >= 3 ? .black : .white }
        return level >= 3 ? .white : .black
    }

    // MARK: - Dates

    private var weekdaySymbols: [String] {
        let symbols = calendar.shortStandaloneWeekdaySymbols
        return (0..<7).map { symbols[($0 + calendar.firstWeekday - 1) % 7] }
    }

    private func weekdayIndex(_ date: Date) -> Int {
        (calendar.component(.weekday, from: date) - calendar.firstWeekday + 7) % 7
    }

    private var weekStarts: [Date] {
        guard let first = days.first?.day, let last = days.last?.day,
              var start = calendar.dateInterval(of: .weekOfYear, for: first)?.start else { return [] }
        var result: [Date] = []
        while start <= last {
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
