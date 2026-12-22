import ApexWatchKit
import SwiftUI

/// The title of a settings card, with the button that sends it to the watch.
private struct ApplyHeader: View {
    @Environment(AppModel.self) private var model
    let title: String
    let symbol: String
    let changed: Bool
    let apply: () -> Void

    var body: some View {
        HStack {
            Label(title, systemImage: symbol).font(.headline)
            Spacer()
            Button(String(localized: "Apply"), action: apply)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(model.isBusy || !changed)
        }
    }
}

/// The goals the watch counts toward.
struct GoalsCard: View {
    @Environment(AppModel.self) private var model
    let goals: DailyGoals
    @State private var draft: DailyGoals

    init(goals: DailyGoals) {
        self.goals = goals
        _draft = State(initialValue: goals)
    }

    var body: some View {
        Card {
            ApplyHeader(title: String(localized: "Daily Goals"), symbol: "flame", changed: draft != goals) {
                model.applyGoals(draft)
            }
            row(HealthMetric.steps, Double(draft.steps), $draft.steps, 1000...50_000, 500)
            row(HealthMetric.energy, Double(draft.calories) / 1000, $draft.calories, 50_000...3_000_000, 50_000)
            row(HealthMetric.distance, Double(draft.distanceMeters) / 1000, $draft.distanceMeters, 500...50_000, 500)
            row(HealthMetric.activeTime, Double(draft.sportSeconds) / 60, $draft.sportSeconds, 300...21_600, 300)
            row(HealthMetric.sleep, Double(draft.sleepSeconds), $draft.sleepSeconds, 14_400...43_200, 1800)
        }
    }

    private func row(_ metric: HealthMetric, _ shown: Double, _ value: Binding<Int>, _ range: ClosedRange<Int>, _ step: Int) -> some View {
        Stepper(value: value, in: range, step: step) {
            HStack {
                Text(metric.title).foregroundStyle(.secondary)
                Spacer()
                Text(metric.text(shown)).monospacedDigit()
            }
            .font(.callout)
        }
    }
}

/// What the watch measures by itself through the day and night.
struct MonitoringCard: View {
    @Environment(AppModel.self) private var model
    let monitoring: HealthMonitoring
    @State private var draft: HealthMonitoring

    init(monitoring: HealthMonitoring) {
        self.monitoring = monitoring
        _draft = State(initialValue: monitoring)
    }

    private var intervals: [Int] { Set([5, 10, 15, 30, 60, draft.heartRateMinutes]).filter { $0 > 0 }.sorted() }

    var body: some View {
        Card {
            ApplyHeader(title: String(localized: "Health Monitoring"), symbol: "waveform.path.ecg", changed: draft != monitoring) {
                model.applyMonitoring(draft)
            }
            Picker(String(localized: "Heart Rate"), selection: $draft.heartRateMinutes) {
                Text(String(localized: "Off")).tag(0)
                ForEach(intervals, id: \.self) { Text(String(localized: "Every \($0) min")).tag($0) }
            }
            Toggle(String(localized: "Stress during the day"), isOn: $draft.stress)
            Toggle(String(localized: "Blood oxygen during sleep"), isOn: $draft.sleepOxygen)
            Text(String(localized: "More frequent readings use more of the watch's battery."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
