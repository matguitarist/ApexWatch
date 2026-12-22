import ApexWatchKit
import SwiftUI

extension VitalKind {
    /// The measure whose symbol and units it uses.
    var metric: HealthMetric {
        switch self {
        case .sleepingHeartRate: .heartRate
        case .restingHeartRate: .restingHeartRate
        case .oxygen: .oxygen
        case .sleep: .sleep
        }
    }

    var title: String { self == .sleepingHeartRate ? String(localized: "Heart Rate Asleep") : metric.title }
}

extension Vital.Status {
    var title: String {
        switch self {
        case .below: String(localized: "Below usual")
        case .usual: String(localized: "Usual")
        case .above: String(localized: "Above usual")
        }
    }
}

extension SleepScore.Level {
    var title: String {
        switch self {
        case .excellent: String(localized: "Excellent")
        case .good:      String(localized: "Good")
        case .fair:      String(localized: "Fair")
        case .low:       String(localized: "Low")
        }
    }
}

/// Last night's measures, each against what is usual for you.
struct VitalsCard: View {
    let vitals: [Vital]

    private var headline: String {
        let known = vitals.compactMap(\.status), out = known.filter { $0 != .usual }.count
        if known.isEmpty { return String(localized: "Wear your watch to bed for a week to see your usual range.") }
        return switch out {
        case 0: String(localized: "Everything is in your usual range.")
        case 1: String(localized: "One measure is outside your usual range.")
        default: String(localized: "\(out) measures are outside your usual range.")
        }
    }

    var body: some View {
        Card {
            Text("Last Night").font(.headline)
            Text(headline).font(.callout).foregroundStyle(.secondary)
            Grid(alignment: .leading, horizontalSpacing: Space.xl, verticalSpacing: Space.md) {
                ForEach(vitals) { vital in
                    GridRow {
                        Label(vital.kind.title, systemImage: vital.kind.metric.symbol)
                        UsualRangeBar(vital: vital)
                        Text(vital.kind.metric.text(vital.value)).fontWeight(.semibold).monospacedDigit()
                        if let status = vital.status {
                            Text(status.title).foregroundStyle(status == .usual ? .secondary : .primary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .font(.callout)
        }
        .gridProbe("vitals", area: "detail")
    }
}

/// The usual range as a band in the middle half, and the value as a dot.
private struct UsualRangeBar: View {
    let vital: Vital

    var body: some View {
        GeometryReader { proxy in
            Capsule().fill(.quaternary)
            if let range = vital.range {
                let half = (range.upperBound - range.lowerBound) / 2
                let place = 0.5 + (vital.value - range.lowerBound - half) / half * 0.25
                Capsule().fill(Palette.accent.opacity(0.35))
                    .frame(width: proxy.size.width / 2)
                    .offset(x: proxy.size.width / 4) // grid: ok the band is the middle half
                Circle().fill(vital.status == .usual ? AnyShapeStyle(Palette.accent) : AnyShapeStyle(.primary))
                    .frame(width: 12, height: 12)
                    .position(x: proxy.size.width * min(0.97, max(0.03, place)), y: proxy.size.height / 2) // grid: ok placed by its value
            }
        }
        .frame(height: 8)
        .frame(minWidth: 120, maxWidth: 360)
        .help(help)
        .accessibilityHidden(true)
    }

    private var help: String {
        guard let range = vital.range else { return "" }
        let metric = vital.kind.metric
        return String(localized: "Usually \(metric.text(range.lowerBound)) to \(metric.text(range.upperBound))")
    }
}

/// The night's score and the three things it is made of.
struct SleepScoreCard: View {
    let score: SleepScore
    let usualBedtime: Double?

    var body: some View {
        Card {
            Text("Sleep Score").font(.headline)
            HStack(alignment: .center, spacing: Space.section) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(score.total.formatted(.number.locale(.app))).font(.largeTitle.weight(.semibold))
                    Text(score.level.title).foregroundStyle(.secondary)
                }
                .frame(minWidth: 88, alignment: .leading)
                Grid(alignment: .leading, horizontalSpacing: Space.xl, verticalSpacing: Space.sm) {
                    row(String(localized: "Time asleep"), score.duration, of: 50)
                    if let bedtime = score.bedtime { row(String(localized: "Steady bedtime"), bedtime, of: 30) }
                    row(String(localized: "Few interruptions"), score.interruptions, of: 20)
                }
            }
            if let usualBedtime, let time = Calendar.current.date(bySettingHour: (Int(usualBedtime) / 60 + 12) % 24, minute: Int(usualBedtime) % 60, second: 0, of: Date()) {
                Text("You usually fall asleep around \(time.formatted(.dateTime.hour().minute().locale(.app))).").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("Bedtime counts once you have worn the watch for a few nights.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .gridProbe("sleep-score", area: "detail")
    }

    private func row(_ title: String, _ points: Int, of most: Int) -> some View {
        GridRow {
            Text(title)
            GeometryReader { proxy in
                Capsule().fill(.quaternary)
                Capsule().fill(Palette.accent).frame(width: max(8, proxy.size.width * Double(points) / Double(most)))
            }
            .frame(height: 8)
            .frame(maxWidth: 360)
            .accessibilityHidden(true)
            Text("\(points) of \(most)").monospacedDigit().foregroundStyle(.secondary)
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
}
