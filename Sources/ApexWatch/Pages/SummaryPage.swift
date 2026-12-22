import ApexWatchKit
import SwiftUI

/// Today at a glance. Every card opens its page.
struct SummaryPage: View {
    @Environment(AppModel.self) private var model

    private var health: HealthAnalytics { model.health.health }
    private let today = Date()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                PageHeader(symbol: "heart.text.square", title: String(localized: "Summary"), summary: status) {
                    SyncButton()
                }
                HealthBanner()
                if let monitoring = model.health.monitoring, monitoring.heartRateMinutes == 0 { monitoringHint }
                if health.database.isEmpty {
                    ContentUnavailableView {
                        Label("No Health Data Yet", systemImage: "heart.text.square")
                    } description: {
                        Text("Wear your watch, then sync it to see your steps, heart rate, sleep and workouts here.")
                    }
                    .frame(maxWidth: .infinity, minHeight: 280)
                    .cardBackground()
                } else {
                    activity
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: Space.lg)], spacing: Space.lg) {
                        metricCard(.heartRate)
                        metricCard(.restingHeartRate)
                        sleepCard
                        metricCard(.oxygen)
                        metricCard(.stress)
                        workoutCard
                    }
                    .gridProbe("summary-cards", area: "detail")
                    let vitals = health.vitals(on: today)
                    if !vitals.isEmpty { VitalsCard(vitals: vitals) }
                    trends
                }
            }
            .padding(Space.margin)
        }
        .navigationTitle(String(localized: "Summary"))
    }

    private var status: String {
        let day = today.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(.app))
        guard let last = model.health.lastSync else { return day }
        return String(localized: "\(day). Synced \(last.formatted(.relative(presentation: .named).locale(.app))).")
    }

    private var monitoringHint: some View {
        HStack(spacing: Space.md) {
            Image(systemName: "waveform.path.ecg").foregroundStyle(Palette.accentText)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Your watch isn't measuring your heart rate").font(.headline)
                Text("Turn on monitoring to record heart rate every 10 minutes, stress, and blood oxygen during sleep.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Turn On") { model.applyMonitoring(.recommended) }
                .disabled(model.isBusy)
        }
        .padding(Space.lg)
        .cardBackground(Radius.banner)
    }

    // MARK: Cards

    private var activity: some View {
        let metrics: [HealthMetric] = [.steps, .energy, .activeTime]
        return card(.activity) {
            HStack(spacing: Space.section) {
                GoalRings(fractions: metrics.map { m in health.goal(m).map { (health.value(m, on: today) ?? 0) / $0 } ?? 0 })
                Grid(alignment: .leading, horizontalSpacing: Space.xxl, verticalSpacing: Space.md) {
                    ForEach(metrics + [.distance]) { metric in
                        GridRow {
                            Label(metric.title, systemImage: metric.symbol).foregroundStyle(.secondary)
                            Text(metric.text(health.value(metric, on: today) ?? 0)).font(.title3.weight(.semibold))
                            if let goal = health.goal(metric) {
                                Text("of \(metric.text(goal))").foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
                WeekBars(values: lastWeek(.steps))
            }
        }
    }

    private func metricCard(_ metric: HealthMetric) -> some View {
        let day = health.buckets(metric, .week, containing: today).last { Calendar.current.isDate($0.start, inSameDayAs: today) }
        return card(metric.page) {
            Label(metric.title, systemImage: metric.symbol).font(.headline)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    if let latest = health.latest(metric) {
                        Text(metric.text(Double(latest.v))).font(.title2.weight(.semibold))
                        Text(Date(timeIntervalSince1970: Double(latest.t)).formatted(.relative(presentation: .named).locale(.app)))
                            .font(.caption).foregroundStyle(.secondary)
                        if let day, day.high > day.low {
                            Text("\(Int(day.low)) to \(Int(day.high)) today").font(.caption).foregroundStyle(.secondary)
                        }
                    } else {
                        Text("No readings").foregroundStyle(.secondary)
                    }
                }
                Spacer()
                WeekBars(values: lastWeek(metric))
            }
        }
    }

    private var sleepCard: some View {
        card(.sleep) {
            Label("Sleep", systemImage: "bed.double").font(.headline)
            if let night = health.mainSleep(on: today) {
                Text(HealthMetric.sleep.text(health.value(.sleep, on: today) ?? night.asleep)).font(.title2.weight(.semibold))
                if let score = health.sleepScore(on: today) {
                    Text("Score \(score.total), \(score.level.title.lowercased(with: .app))").font(.callout)
                }
                StageBar(seconds: night.stages)
                Text("\(time(night.start)) to \(time(night.end))").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("No sleep recorded last night").foregroundStyle(.secondary)
            }
        }
    }

    private var workoutCard: some View {
        card(.workouts) {
            if let last = health.database.workouts.last {
                Label("Last Workout", systemImage: last.symbol).font(.headline)
                Text(last.title).font(.title2.weight(.semibold))
                Text("\(HealthMetric.duration(Double(last.sec))), \(HealthMetric.energy.text(Double(last.cal) / 1000))")
                    .font(.caption).foregroundStyle(.secondary)
                Text(Date(timeIntervalSince1970: Double(last.t)).formatted(.relative(presentation: .named).locale(.app)))
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Label("Last Workout", systemImage: "figure.run").font(.headline)
                Text("No workouts yet").foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var trends: some View {
        let trends = [HealthMetric.steps, .activeTime, .sleep, .restingHeartRate, .stress]
            .compactMap { health.trend($0, today: today) }
            .filter { abs($0.change) >= 0.02 }
        if !trends.isEmpty {
            Card {
                Text("Last 7 Days").font(.headline)
                ForEach(trends) { trend in
                    HStack(spacing: Space.md) {
                        Image(systemName: trend.change > 0 ? "arrow.up.right" : "arrow.down.right")
                            .foregroundStyle(Palette.accentText)
                            .frame(width: 16)
                        Text(trend.metric.title)
                        Spacer()
                        Text("\(trend.metric.text(trend.recent)) a day, was \(trend.metric.text(trend.previous))")
                            .foregroundStyle(.secondary)
                        Text(trend.change.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always()).locale(.app)))
                            .monospacedDigit()
                            .frame(width: 56, alignment: .trailing)
                    }
                    .font(.callout)
                }
            }
        }
    }

    private func card(_ page: SidebarItem, @ViewBuilder content: () -> some View) -> some View {
        Button { model.sidebar = page } label: {
            Card(content: content).contentShape(.rect(cornerRadius: Radius.card))
        }
        .buttonStyle(.plain)
        .accessibilityHint(String(localized: "Opens \(page.title)"))
    }

    private func lastWeek(_ metric: HealthMetric) -> [Double] {
        (0..<7).reversed().map { back in
            Calendar.current.date(byAdding: .day, value: -back, to: today).flatMap { health.value(metric, on: $0) } ?? 0
        }
    }

    private func time(_ date: Date) -> String { date.formatted(.dateTime.hour().minute().locale(.app)) }
}

extension SleepSession {
    var stages: [SleepStage: TimeInterval] {
        Dictionary(uniqueKeysWithValues: SleepStage.allCases.map { ($0, seconds(in: $0)) })
    }
}
