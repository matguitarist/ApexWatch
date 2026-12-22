import ApexWatchKit
import SwiftUI

/// Every workout recorded on the watch, newest first.
struct WorkoutsPage: View {
    @Environment(AppModel.self) private var model

    private var workouts: [Workout] { model.health.database.workouts.reversed() }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Space.lg) {
                PageHeader(symbol: "figure.run", title: String(localized: "Workouts"),
                           summary: String(localized: "Workouts you start on the watch show up here after a sync.")) {
                    SyncButton()
                }
                HealthBanner()
                if workouts.isEmpty {
                    ContentUnavailableView(String(localized: "No Workouts Yet"), systemImage: "figure.run",
                                           description: Text("Start one from the watch's Workout menu, then sync."))
                        .frame(maxWidth: .infinity, minHeight: 280)
                        .cardBackground()
                }
                ForEach(workouts, id: \.t) { WorkoutRow(workout: $0) }
            }
            .padding(Space.margin)
        }
        .navigationTitle(String(localized: "Workouts"))
    }
}

private struct WorkoutRow: View {
    let workout: Workout

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            HStack(spacing: Space.md) {
                IconTile(symbol: workout.symbol)
                VStack(alignment: .leading, spacing: 2) {
                    Text(workout.title).font(.headline)
                    Text(Date(timeIntervalSince1970: Double(workout.t))
                        .formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute().locale(.app)))
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
            }
            HStack(alignment: .top, spacing: Space.section) {
                fact(String(localized: "Duration"), HealthMetric.duration(Double(workout.sec)))
                fact(String(localized: "Active Energy"), HealthMetric.energy.text(Double(workout.cal) / 1000))
                if workout.cm > 0 { fact(String(localized: "Distance"), HealthMetric.distance.text(Double(workout.cm) / 100_000)) }
                if let speed = workout.speed { fact(String(localized: "Average Speed"), speed) }
                if workout.avgBpm > 0 { fact(String(localized: "Average Heart Rate"), HealthMetric.heartRate.text(Double(workout.avgBpm))) }
                if workout.maxBpm > 0 { fact(String(localized: "Highest"), HealthMetric.heartRate.text(Double(workout.maxBpm))) }
            }
            if workout.zones.reduce(0, +) > 0 { zones }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.lg)
        .cardBackground()
    }

    private func fact(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.body.weight(.medium)).monospacedDigit()
        }
    }

    private var zones: some View {
        let names = [String(localized: "Easy"), String(localized: "Warm-up"), String(localized: "Fat burn"),
                     String(localized: "Aerobic"), String(localized: "Anaerobic"), String(localized: "Maximum")]
        let total = Double(workout.zones.reduce(0, +))
        return VStack(alignment: .leading, spacing: Space.xs) {
            Text("Heart rate zones").font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: Space.lg) {
                ForEach(Array(zip(names, workout.zones).enumerated()), id: \.offset) { _, zone in
                    let share = Double(zone.1) / total
                    VStack(alignment: .leading, spacing: Space.xs) {
                        ProgressView(value: share).accessibilityHidden(true)
                        Text(zone.0).font(.caption)
                        Text(share.formatted(.percent.precision(.fractionLength(0)).locale(.app)))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
