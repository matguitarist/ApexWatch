import ApexWatchKit
import Charts
import SwiftUI

/// The day, week, month or year on screen, with arrows to move.
struct RangeBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var health = model.health
        HStack(spacing: Space.sm) {
            Picker(String(localized: "Range"), selection: $health.range) {
                ForEach(HealthRange.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            Spacer()
            Text(health.range.text(health.health.interval(health.range, containing: health.date)))
                .font(.headline)
            Button { health.step(-1) } label: { Label(String(localized: "Previous"), systemImage: "chevron.left") }
                .help(String(localized: "Show the previous period"))
            Button { health.step(1) } label: { Label(String(localized: "Next"), systemImage: "chevron.right") }
                .help(String(localized: "Show the next period"))
                .disabled(!health.canGoForward)
            Button(String(localized: "Today")) { health.date = Date() }
                .disabled(!health.canGoForward)
        }
        .labelStyle(.iconOnly)
    }
}

/// Sync, its progress, and what went wrong.
struct SyncButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Button(String(localized: "Sync Watch")) { model.syncHealth() }
            .buttonStyle(.borderedProminent)
            .disabled(model.isBusy)
            .help(String(localized: "Get new health data from the watch (⌘R)"))
        if case .running(let fraction) = model.health.sync {
            ProgressView(value: fraction)
                .frame(width: 120)
                .accessibilityLabel(String(localized: "Syncing"))
        } else if model.connectionState == .connecting {
            ProgressView().controlSize(.small)
        }
    }
}

/// A line of news under a page header: an error or a result.
struct HealthBanner: View {
    @Environment(AppModel.self) private var model

    private var text: String? {
        if case .failed(let reason) = model.health.sync { return reason }
        return model.health.message
    }

    var body: some View {
        if let text {
            HStack(spacing: Space.sm) {
                Image(systemName: "info.circle").foregroundStyle(Palette.accentText)
                Text(text).font(.callout)
                Spacer()
                Button(String(localized: "Dismiss")) {
                    model.health.message = nil
                    if !model.health.isSyncing { model.health.sync = .idle }
                }
                .buttonStyle(.link)
            }
            .padding(Space.md)
            .cardBackground(Radius.banner)
        }
    }
}

/// A number with its name.
struct StatTile: View {
    let title: String
    let value: String
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(title).font(.callout).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold))
            if let note { Text(note).font(.caption).foregroundStyle(.secondary) }
        }
        .padding(Space.lg)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
        .cardBackground()
        .accessibilityElement(children: .combine)
    }
}

/// Bars for totals, low-to-high bars for readings, and the readings themselves for a day.
struct MetricChart: View {
    let metric: HealthMetric
    let range: HealthRange
    let interval: DateInterval
    let buckets: [HealthBucket]
    var readings: [Reading] = []
    var goal: Double?
    @Binding var selected: Date?

    private var unit: Calendar.Component { range == .day ? .hour : range == .year ? .month : .day }
    private var chosen: HealthBucket? { selected.flatMap { s in buckets.first { $0.start <= s && s < $0.end } } }

    var body: some View {
        Chart {
            if metric.isTotal {
                ForEach(buckets) { b in
                    BarMark(x: .value("Date", b.start, unit: unit), y: .value(metric.title, metric.plotted(b.value)), width: .ratio(0.65))
                        .foregroundStyle(Palette.accent)
                        .opacity(chosen == nil || chosen == b ? 1 : 0.4)
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
                }
                if let goal, range != .day {
                    RuleMark(y: .value("Goal", metric.plotted(goal)))
                        .foregroundStyle(Color.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))                }
            } else if range == .day {
                ForEach(readings, id: \.t) { r in
                    LineMark(x: .value("Time", Date(timeIntervalSince1970: Double(r.t))), y: .value(metric.title, r.v))
                        .foregroundStyle(Palette.accent)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .symbol { if readings.count < 24 { Circle().fill(Palette.accent).frame(width: 8, height: 8) } }
                }
            } else {
                ForEach(buckets) { b in
                    BarMark(x: .value("Date", b.start, unit: unit), yStart: .value("Lowest", b.low),
                            yEnd: .value("Highest", max(b.high, b.low + 1)), width: .ratio(0.4))
                        .foregroundStyle(Palette.accent.opacity(0.4))
                        .clipShape(Capsule())
                    PointMark(x: .value("Date", b.start, unit: unit), y: .value("Average", b.value))
                        .foregroundStyle(Palette.accent)
                        .symbolSize(64)
                }
            }
            if let chosen {
                RuleMark(x: .value("Date", chosen.start, unit: unit))
                    .foregroundStyle(Color.secondary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                        VStack(alignment: .leading, spacing: Space.xs) {
                            Text(range.text(bucket: chosen.start)).font(.caption).foregroundStyle(.secondary)
                            Text(metric.text(chosen.value)).font(.headline)
                            if !metric.isTotal, chosen.high > chosen.low {
                                Text("\(Int(chosen.low)) to \(Int(chosen.high))").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .padding(Space.sm)
                        .background(.regularMaterial, in: .rect(cornerRadius: Radius.control))
                    }
            }
        }
        .chartXScale(domain: interval.start...interval.end)
        .chartYScale(domain: yDomain)
        .chartXSelection(value: $selected)
        .chartXAxis { axis }
        .chartYAxis {
            AxisMarks(position: .trailing) { value in
                AxisGridLine()
                AxisValueLabel()
            }
        }
        .chartYAxisLabel(metric.axisUnit)
    }

    /// Totals start at zero; readings fill the height with a little room.
    private var yDomain: ClosedRange<Double> {
        if metric.isTotal {
            let top = max(buckets.map { metric.plotted($0.value) }.max() ?? 0, range == .day ? 0 : metric.plotted(goal ?? 0))
            return 0...max(top * 1.15, 1)
        }
        let low = buckets.map(\.low).min() ?? 0, high = buckets.map(\.high).max() ?? 100
        if metric == .oxygen { return min(low - 2, 88)...100 }
        return max(0, ((low - 8) / 10).rounded(.down) * 10)...((high + 8) / 10).rounded(.up) * 10
    }

    @AxisContentBuilder
    private var axis: some AxisContent {
        switch range {
        case .day:
            AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.hour().locale(.app))
            }
        case .week:
            AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday().locale(.app), centered: true) }
        case .month:
            AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.day().month().locale(.app))
            }
        case .year:
            AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.narrow).locale(.app), centered: true) }
        }
    }
}

/// Names the dashed line of a chart.
struct GoalKey: View {
    let text: String

    var body: some View {
        HStack(spacing: Space.sm) {
            HStack(spacing: Space.xs) {
                ForEach(0..<3, id: \.self) { _ in Rectangle().frame(width: 4, height: 1) }
            }
            Text("Goal: \(text)")
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }
}

/// Seven small bars, today last.
struct WeekBars: View {
    let values: [Double]

    var body: some View {
        let top = max(values.max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: Space.xs) {
            ForEach(values.indices, id: \.self) { i in
                RoundedRectangle(cornerRadius: 2)
                    .fill(Palette.accent.opacity(i == values.count - 1 ? 1 : 0.4))
                    .frame(width: 8, height: max(2, 40 * values[i] / top))
            }
        }
        .frame(height: 40, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// How much of the day's goals is done: steps outside, then energy, then active time.
struct GoalRings: View {
    let fractions: [Double]

    var body: some View {
        ZStack {
            ForEach(fractions.indices, id: \.self) { i in
                let style = Palette.accent.opacity([1, 0.7, 0.45][i % 3])
                Circle().stroke(.quaternary, lineWidth: 12)
                    .padding(CGFloat(i) * 16 + 8)
                Circle().trim(from: 0, to: min(1, fractions[i]))
                    .stroke(style, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(CGFloat(i) * 16 + 8)
            }
        }
        .frame(width: 144, height: 144)
        .accessibilityHidden(true)
    }
}

/// How a night or a period splits into stages.
struct StageBar: View {
    let seconds: [SleepStage: TimeInterval]

    var body: some View {
        let total = max(1, seconds.values.reduce(0, +))
        GeometryReader { proxy in
            HStack(spacing: 2) {
                ForEach(SleepStage.ordered.filter { (seconds[$0] ?? 0) > 0 }, id: \.self) { stage in
                    Rectangle().fill(stage.style)
                        .frame(width: max(2, (proxy.size.width - 6) * (seconds[stage] ?? 0) / total))
                }
            }
        }
        .frame(height: 12)
        .clipShape(.capsule)
        .accessibilityHidden(true)
    }
}
