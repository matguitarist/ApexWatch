import ApexWatchKit
import Foundation

/// Made-up health records for snapshots (APP_SEED=1): 60 days, the same every time for a given day.
enum SeedData {
    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return state ^ (state >> 29)
        }
    }

    static func health(goals: DailyGoals?, now: Date = Date()) -> HealthDatabase {
        var dice = Dice(state: 42)
        var database = HealthDatabase()
        database.goals = goals
        let calendar = Calendar.current, today = calendar.startOfDay(for: now)
        var activity: [ActivityRecord] = [], heart: [Reading] = [], oxygen: [Reading] = [], stress: [Reading] = []
        var resting: [Reading] = [], sleep: [SleepMark] = [], workouts: [Workout] = []

        for back in (0..<60).reversed() {
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
            let start = Int(day.timeIntervalSince1970)
            func at(_ minute: Int) -> Int { start + minute * 60 }
            let lively = Double.random(in: 0.7...1.3, using: &dice) * (back < 7 ? 1.15 : 1)

            // Asleep from about 23:10 the evening before to about 6:50.
            var minute = -50 + Int.random(in: -30...30, using: &dice)
            sleep.append(SleepMark(t: at(minute), node: 1))
            for cycle in 0..<5 {
                for (node, length) in [(4, 45), (5, cycle < 3 ? 32 : 10), (3, 10 + cycle * 6)] {
                    sleep.append(SleepMark(t: at(minute), node: node))
                    minute += length + Int.random(in: -6...6, using: &dice)
                }
                if cycle == 2 { sleep.append(SleepMark(t: at(minute), node: 2)); minute += 8 }
            }
            sleep.append(SleepMark(t: at(minute), node: 6))

            for hour in 7..<23 {
                let busy: Double = [8, 12, 17, 18].contains(hour) ? 1300 : 330
                let steps = Int(busy * lively * Double.random(in: 0.5...1.4, using: &dice))
                activity.append(ActivityRecord(t: at(hour * 60), steps: steps, cal: steps * 42, cm: steps * 72, sec: steps / 3, bpm: 88))
            }
            for tick in stride(from: 0, to: 1440, by: 10) {
                let asleep = tick < 410, busy = (1020...1130).contains(tick)
                let base = asleep ? 54 : busy ? 112 : 72
                heart.append(Reading(t: at(tick), v: base + Int.random(in: -6...10, using: &dice)))
                if tick % 30 == 0 {
                    if asleep { oxygen.append(Reading(t: at(tick), v: Int.random(in: 94...99, using: &dice))) }
                    else { stress.append(Reading(t: at(tick), v: Int.random(in: 18...62, using: &dice))) }
                }
            }
            resting.append(Reading(t: at(420), v: 57 + Int.random(in: -2...3, using: &dice)))
            if back % 3 == 1 {
                let run = back % 2 == 0, length = Int.random(in: 1700...2900, using: &dice)
                workouts.append(Workout(t: at(1030), end: at(1030) + length, sport: run ? 2 : 6, steps: run ? length * 2 : 0,
                                        cal: length * 160, cm: length * (run ? 280 : 620), sec: length, avgBpm: 138, maxBpm: 169,
                                        minBpm: 92, zones: [60, 240, 700, 900, 380, 40]))
            }
        }
        let limit = Int(now.timeIntervalSince1970)
        func past<R: HealthRecord>(_ records: [R]) -> [R] { records.filter { $0.t <= limit } }
        database.merge(.activity(past(activity)))
        database.merge(.heartRate(past(heart)))
        database.merge(.oxygen(past(oxygen)))
        database.merge(.stress(past(stress)))
        database.merge(.restingHeartRate(past(resting)))
        database.merge(.sleep(past(sleep)))
        database.merge(.workouts(past(workouts)))
        return database
    }
}
