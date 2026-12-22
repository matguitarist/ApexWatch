import ApexWatchKit
import SwiftUI

extension HealthMetric {
    var title: String {
        switch self {
        case .steps:            String(localized: "Steps")
        case .energy:           String(localized: "Active Energy")
        case .distance:         String(localized: "Distance")
        case .activeTime:       String(localized: "Active Time")
        case .heartRate:        String(localized: "Heart Rate")
        case .restingHeartRate: String(localized: "Resting Heart Rate")
        case .oxygen:           String(localized: "Blood Oxygen")
        case .stress:           String(localized: "Stress")
        case .sleep:            String(localized: "Sleep")
        }
    }

    var symbol: String {
        switch self {
        case .steps:            "figure.walk"
        case .energy:           "flame"
        case .distance:         "point.bottomleft.forward.to.point.topright.scurvepath"
        case .activeTime:       "timer"
        case .heartRate:        "heart"
        case .restingHeartRate: "heart.circle"
        case .oxygen:           "lungs"
        case .stress:           "brain.head.profile"
        case .sleep:            "bed.double"
        }
    }

    /// The page that shows it in full.
    var page: SidebarItem {
        switch self {
        case .steps, .energy, .distance, .activeTime: .activity
        case .heartRate, .restingHeartRate: .heart
        case .oxygen, .stress: .vitals
        case .sleep: .sleep
        }
    }

    /// A value with its unit: "8,412", "312 kcal", "7 h 12 min".
    func text(_ value: Double) -> String {
        let whole = Int(value.rounded())
        return switch self {
        case .steps, .stress: whole.formatted(.number.locale(.app))
        case .energy: String(localized: "\(whole.formatted(.number.locale(.app))) kcal")
        case .distance: String(localized: "\(value.formatted(.number.precision(.fractionLength(1)).locale(.app))) km")
        case .activeTime: Self.duration(value * 60)
        case .heartRate, .restingHeartRate: String(localized: "\(whole) bpm")
        case .oxygen: String(localized: "\(whole)%")
        case .sleep: Self.duration(value)
        }
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded())
        if minutes < 60 { return String(localized: "\(minutes) min") }
        if minutes % 60 == 0 { return String(localized: "\(minutes / 60) h") }
        return String(localized: "\(minutes / 60) h \(minutes % 60) min")
    }

    /// The number on a chart's axis: hours for sleep, the plain value for the rest.
    func plotted(_ value: Double) -> Double { self == .sleep ? value / 3600 : value }

    var axisUnit: String {
        switch self {
        case .steps: String(localized: "steps")
        case .energy: String(localized: "kcal")
        case .distance: String(localized: "km")
        case .activeTime: String(localized: "min")
        case .heartRate, .restingHeartRate: String(localized: "bpm")
        case .oxygen: "%"
        case .stress: String(localized: "score, 0 to 100")
        case .sleep: String(localized: "hours")
        }
    }
}

extension HealthRange {
    var title: String {
        switch self {
        case .day:   String(localized: "Day")
        case .week:  String(localized: "Week")
        case .month: String(localized: "Month")
        case .year:  String(localized: "Year")
        }
    }

    func text(_ interval: DateInterval) -> String {
        let last = interval.end.addingTimeInterval(-1)
        return switch self {
        case .day: interval.start.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(.app))
        case .week, .month: "\(interval.start.formatted(.dateTime.day().month().locale(.app))) – \(last.formatted(.dateTime.day().month().year().locale(.app)))"
        case .year: "\(interval.start.formatted(.dateTime.month().year().locale(.app))) – \(last.formatted(.dateTime.month().year().locale(.app)))"
        }
    }

    /// What one bar covers.
    func text(bucket start: Date) -> String {
        switch self {
        case .day: start.formatted(.dateTime.hour().minute().locale(.app))
        case .week, .month: start.formatted(.dateTime.weekday().day().month().locale(.app))
        case .year: start.formatted(.dateTime.month(.wide).year().locale(.app))
        }
    }
}

extension SleepStage {
    /// Top to bottom in the night chart.
    static let ordered: [SleepStage] = [.awake, .rem, .light, .deep]

    var title: String {
        switch self {
        case .awake: String(localized: "Awake")
        case .rem:   String(localized: "REM")
        case .light: String(localized: "Light")
        case .deep:  String(localized: "Deep")
        }
    }

    /// The accent, stronger as sleep gets deeper.
    var style: AnyShapeStyle {
        switch self {
        case .awake: AnyShapeStyle(Color.secondary.opacity(0.5))
        case .rem:   AnyShapeStyle(Palette.accent.opacity(0.35))
        case .light: AnyShapeStyle(Palette.accent.opacity(0.65))
        case .deep:  AnyShapeStyle(Palette.accent)
        }
    }
}

extension Workout {
    private var kind: Int { sport >= 32_768 ? sport - 32_768 : sport }

    /// Kilometers per hour on a bike, minutes per kilometer on foot. nil when too short to tell.
    var speed: String? {
        guard cm >= 50_000, sec > 0 else { return nil }
        let km = Double(cm) / 100_000
        if kind == 6 || kind == 11 {
            let perHour = (km * 3600 / Double(sec)).formatted(.number.precision(.fractionLength(1)).locale(.app))
            return String(localized: "\(perHour) km/h")
        }
        let perKm = Int(Double(sec) / km)
        return String(localized: "\("\(perKm / 60):\(String(format: "%02d", perKm % 60))") /km")
    }

    var title: String {
        switch kind {
        case 1, 128:              String(localized: "Outdoor Walk")
        case 2:                   String(localized: "Outdoor Run")
        case 3:                   String(localized: "Hike")
        case 4, 16, 103, 153:     String(localized: "Climbing")
        case 5:                   String(localized: "Trail Run")
        case 6:                   String(localized: "Cycling")
        case 7:                   String(localized: "Outdoor Swim")
        case 8, 112, 129:         String(localized: "Indoor Walk")
        case 9, 127:              String(localized: "Indoor Run")
        case 11:                  String(localized: "Indoor Cycling")
        case 12:                  String(localized: "Elliptical")
        case 13:                  String(localized: "Yoga")
        case 14:                  String(localized: "Rowing")
        case 15:                  String(localized: "Pool Swim")
        case 21:                  String(localized: "HIIT")
        case 10, 22...24, 26, 27, 29...39, 101, 104...106, 114, 124, 131...133, 160:
                                  String(localized: "Strength Training")
        case 25:                  String(localized: "Stairs")
        case 28:                  String(localized: "Pilates")
        case 54...58, 115, 116, 118, 145...151, 155, 163, 164:
                                  String(localized: "Dance")
        case 59...67:             String(localized: "Martial Arts")
        case 53, 68:              String(localized: "Soccer")
        case 69:                  String(localized: "Basketball")
        case 70, 142:             String(localized: "Volleyball")
        case 71:                  String(localized: "Badminton")
        case 72:                  String(localized: "Table Tennis")
        case 80, 81, 156:         String(localized: "Skiing")
        case 82, 109:             String(localized: "Hockey")
        case 83, 138, 139, 168:   String(localized: "Skating")
        case 102:                 String(localized: "Jump Rope")
        case 107:                 String(localized: "Tennis")
        case 108:                 String(localized: "Baseball")
        case 117:                 String(localized: "Golf")
        default:                  String(localized: "Workout")
        }
    }

    var symbol: String {
        switch kind {
        case 1, 8, 112, 128, 129: "figure.walk"
        case 2, 5, 9, 127:        "figure.run"
        case 3:                   "figure.hiking"
        case 4, 16, 103, 153:     "figure.climbing"
        case 6, 11:               "figure.outdoor.cycle"
        case 7, 15:               "figure.pool.swim"
        case 12:                  "figure.elliptical"
        case 13:                  "figure.yoga"
        case 14:                  "figure.rower"
        case 25:                  "figure.stairs"
        default:                  "figure.mixed.cardio"
        }
    }
}
