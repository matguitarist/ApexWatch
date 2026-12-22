import ApexWatchKit
import Charts
import SwiftUI

/// The night stage by stage, or sleep per day over a longer span.
struct SleepPage: View {
    @Environment(AppModel.self) private var model
    @State private var selected: Date?

    private var health: HealthAnalytics { model.health.health }
    private var range: HealthRange { model.health.range }
    private var buckets: [HealthBucket] { health.buckets(.sleep, range, containing: model.health.date) }
    private var nights: [SleepSession] {
        let span = health.interval(range, containing: model.health.date)
        return health.sessions.filter { $0.end >= span.start && $0.end < span.end }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                PageHeader(symbol: "bed.double", title: String(localized: "Sleep"),
                           summary: String(localized: "Your nights, filed under the morning you woke up. Stages are the watch's estimate.")) {
                    SyncButton()
                }
                HealthBanner()
                RangeBar()
                VStack(alignment: .leading, spacing: Space.md) {
                    HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
                        Text(headline).font(.title.weight(.semibold))
                        Text(range == .day ? String(localized: "asleep") : String(localized: "a night on average"))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if range != .day, let goal = health.goal(.sleep) { GoalKey(text: HealthMetric.sleep.text(goal)) }
                    }
                    if range == .day, let night = health.mainSleep(on: model.health.date) {
                        nightChart(night).frame(height: 220)
                    } else if range != .day, !buckets.isEmpty {
                        MetricChart(metric: .sleep, range: range, interval: health.interval(range, containing: model.health.date),
                                    buckets: buckets, goal: health.goal(.sleep), selected: $selected)
                            .frame(height: 220)
                    } else {
                        ContentUnavailableView(String(localized: "No Sleep Recorded"), systemImage: "bed.double",
                                               description: Text("Wear the watch to bed, then sync in the morning."))
                            .frame(maxWidth: .infinity, minHeight: 220)
                    }
                }
                .padding(Space.lg)
                .cardBackground()
                .gridProbe("sleep-chart", area: "detail")
                if range == .day, let score = health.sleepScore(on: model.health.date) {
                    SleepScoreCard(score: score, usualBedtime: health.usualBedtime(before: model.health.date))
                }
                if !nights.isEmpty { stages }
            }
            .padding(Space.margin)
        }
        .navigationTitle(String(localized: "Sleep"))
    }

    private var headline: String {
        guard !buckets.isEmpty || range == .day else { return "–" }
        if range == .day { return health.value(.sleep, on: model.health.date).map { HealthMetric.sleep.text($0) } ?? "–" }
        return HealthMetric.sleep.text(buckets.reduce(0) { $0 + $1.value } / Double(buckets.count))
    }

    private func nightChart(_ night: SleepSession) -> some View {
        Chart(night.segments) { s in
            BarMark(xStart: .value("From", s.start), xEnd: .value("To", s.end), y: .value("Stage", s.stage.title), height: .ratio(0.7))
                .foregroundStyle(s.stage.style)
                .cornerRadius(4)
        }
        .chartYScale(domain: SleepStage.ordered.map(\.title))
        .chartXScale(domain: night.start...night.end)
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.hour().locale(.app))
            }
        }
        .chartYAxis { AxisMarks(preset: .extended, position: .leading) { _ in AxisValueLabel(centered: true) } }
    }

    /// Time in each stage, a night on average for longer spans.
    private var stages: some View {
        let count = Double(max(1, Set(nights.map { Calendar.current.startOfDay(for: $0.end) }).count))
        let seconds = SleepStage.allCases.reduce(into: [SleepStage: TimeInterval]()) { sum, stage in
            sum[stage] = nights.reduce(0) { $0 + $1.seconds(in: stage) } / count
        }
        let total = max(1, seconds.values.reduce(0, +))
        return VStack(alignment: .leading, spacing: Space.md) {
            Text("Stages").font(.headline)
            StageBar(seconds: seconds)
            Grid(alignment: .leading, horizontalSpacing: Space.xl, verticalSpacing: Space.sm) {
                ForEach(SleepStage.ordered, id: \.self) { stage in
                    GridRow {
                        HStack(spacing: Space.sm) {
                            Circle().fill(stage.style).frame(width: 12, height: 12)
                            Text(stage.title)
                        }
                        Text(HealthMetric.duration(seconds[stage] ?? 0)).monospacedDigit()
                        Text(((seconds[stage] ?? 0) / total).formatted(.percent.precision(.fractionLength(0)).locale(.app)))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.lg)
        .cardBackground()
    }
}
