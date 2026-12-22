import ApexWatchKit
import SwiftUI

/// One or more measures of the same kind, over a day, week, month or year.
struct MetricPage: View {
    @Environment(AppModel.self) private var model
    let page: SidebarItem
    let metrics: [HealthMetric]
    @State private var chosen: HealthMetric?
    @State private var selected: Date?

    private var health: HealthAnalytics { model.health.health }
    private var metric: HealthMetric { chosen ?? metrics[0] }
    private var buckets: [HealthBucket] { health.buckets(metric, model.health.range, containing: model.health.date) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                PageHeader(symbol: page.symbol, title: page.title, summary: summary) {
                    SyncButton()
                    ForEach(checks, id: \.self) { check in checkButton(check) }
                }
                HealthBanner()
                Picker(String(localized: "Measure"), selection: Binding(get: { metric }, set: { chosen = $0 })) {
                    ForEach(metrics) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                RangeBar()
                chart
                stats
            }
            .padding(Space.margin)
        }
        .navigationTitle(page.title)
        .onChange(of: metric) { selected = nil }
        .onChange(of: model.health.range) { selected = nil }
    }

    /// The reading that goes with the measure on screen.
    private var checks: [SpotCheck] {
        switch metric {
        case .heartRate: [.heartRate]
        case .oxygen: [.oxygen]
        case .stress: [.stress]
        default: []
        }
    }

    @ViewBuilder
    private func checkButton(_ check: SpotCheck) -> some View {
        Button(String(localized: "Measure Now")) { model.startCheck(check) }
            .buttonStyle(.bordered)
            .disabled(model.isBusy)
            .help(String(localized: "Take a reading with the watch on your wrist"))
        if model.health.checking == check {
            ProgressView().controlSize(.small)
            Text("Measuring, keep still…").font(.callout).foregroundStyle(.secondary)
        }
    }

    private var summary: String {
        switch page {
        case .activity: String(localized: "How much you move, from your watch's records.")
        case .heart: String(localized: "Your heart rate through the day. These readings are for wellness, not for medical use.")
        default: String(localized: "Blood oxygen and stress. These readings are for wellness, not for medical use.")
        }
    }

    private var chart: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
                Text(headline).font(.title.weight(.semibold))
                Text(headlineNote).foregroundStyle(.secondary)
                Spacer()
                if model.health.range != .day, let goal = health.goal(metric) { GoalKey(text: metric.text(goal)) }
            }
            if buckets.isEmpty {
                ContentUnavailableView(String(localized: "No Data"), systemImage: metric.symbol,
                                       description: Text("Nothing was recorded in this period."))
                    .frame(maxWidth: .infinity, minHeight: 260)
            } else {
                MetricChart(metric: metric, range: model.health.range,
                            interval: health.interval(model.health.range, containing: model.health.date),
                            buckets: buckets, readings: health.readings(metric, on: model.health.date),
                            goal: health.goal(metric), selected: $selected)
                    .frame(height: 260)
            }
        }
        .padding(Space.lg)
        .cardBackground()
        .gridProbe("metric-chart", area: "detail")
    }

    /// The day's own total, which can be ahead of its hourly records; the average for longer spans.
    private var value: Double? {
        if model.health.range == .day { return health.value(metric, on: model.health.date) }
        guard !buckets.isEmpty else { return nil }
        return buckets.reduce(0) { $0 + $1.value } / Double(buckets.count)
    }

    private var headline: String { value.map { metric.text($0) } ?? "–" }

    private var headlineNote: String {
        if model.health.range == .day, metric.isTotal { return String(localized: "total") }
        return metric.isTotal ? String(localized: "a day on average") : String(localized: "on average")
    }

    private var stats: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: Space.lg)], spacing: Space.lg) {
            if metric.isTotal {
                if let goal = health.goal(metric) {
                    let share = (health.value(metric, on: model.health.date) ?? 0) / goal
                    StatTile(title: String(localized: "Daily Goal"), value: metric.text(goal),
                             note: model.health.range == .day ? String(localized: "\(Int(share * 100))% reached") : nil)
                    StatTile(title: String(localized: "Goal Streak"), value: String(localized: "\(health.streak(metric, goal: goal, today: Date())) days"))
                }
                if model.health.range == .week || model.health.range == .month, let best = buckets.max(by: { $0.value < $1.value }) {
                    StatTile(title: String(localized: "Best Day"), value: metric.text(best.value), note: model.health.range.text(bucket: best.start))
                }
                if let best = model.health.best(metric) {
                    StatTile(title: String(localized: "Personal Best"), value: metric.text(best.value),
                             note: best.date.formatted(.dateTime.day().month().year().locale(.app)))
                }
            } else if let low = buckets.map(\.low).min(), let high = buckets.map(\.high).max() {
                StatTile(title: String(localized: "Lowest"), value: metric.text(low))
                StatTile(title: String(localized: "Highest"), value: metric.text(high))
                if let latest = health.latest(metric) {
                    StatTile(title: String(localized: "Latest"), value: metric.text(Double(latest.v)),
                             note: Date(timeIntervalSince1970: Double(latest.t)).formatted(.relative(presentation: .named).locale(.app)))
                }
            }
        }
    }
}
