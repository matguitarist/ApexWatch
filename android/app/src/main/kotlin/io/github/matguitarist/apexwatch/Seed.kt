package io.github.matguitarist.apexwatch

import io.github.matguitarist.apexwatch.core.*
import io.github.matguitarist.apexwatch.watch.Watch
import io.github.matguitarist.apexwatch.watch.WatchState
import java.time.LocalDate
import java.time.ZoneId
import kotlin.random.Random

/** Sixty days of sample records, for screenshots of a debug copy. */
object Seed {
    fun show(watch: Watch) = watch.show(
        database(LocalDate.now()),
        WatchState(WatchInfo("000000000000000000", "Apex Fit PLUS Smart Watch", "AP0.1B1.0R0.3"), Battery(false, 82), Monitoring.recommended, 75, Vibration.Medium,
            alarms = listOf(Alarm(1, 6, 45, 0b0111110), Alarm(2, 9, 0, 0b1000001, on = false), Alarm(3, 13, 30)),
            move = MoveReminder(on = true), water = WaterReminder(), heartAlert = HeartRateAlert(on = true), quiet = DoNotDisturb(scheduled = true),
            screenSeconds = 10, raiseToWake = true),
    )

    fun database(today: LocalDate, now: Int = (System.currentTimeMillis() / 1000).toInt()): HealthDatabase {
        val dice = Random(7)
        val activity = mutableListOf<ActivityRecord>()
        val heart = mutableListOf<Reading>()
        val oxygen = mutableListOf<Reading>()
        val stress = mutableListOf<Reading>()
        val resting = mutableListOf<Reading>()
        val sleep = mutableListOf<SleepMark>()
        val workouts = mutableListOf<Workout>()
        for (back in 59 downTo 0) {
            val start = today.minusDays(back.toLong()).atStartOfDay(ZoneId.systemDefault()).toEpochSecond().toInt()
            fun at(minute: Int) = start + minute * 60
            val lively = dice.nextDouble(0.7, 1.3) * if (back < 7) 1.15 else 1.0
            var minute = -50 + dice.nextInt(-30, 30)
            for (cycle in 0..4) {
                for ((node, length) in listOf(4 to 45, 5 to if (cycle < 3) 32 else 10, 3 to 10 + cycle * 6)) {
                    sleep += SleepMark(at(minute), node)
                    minute += length + dice.nextInt(-6, 6)
                }
                if (cycle == 2) { sleep += SleepMark(at(minute), 2); minute += 8 }
            }
            sleep += SleepMark(at(minute), 6)
            for (hour in 7..22) {
                val steps = ((if (hour in listOf(8, 12, 17, 18)) 1300 else 330) * lively * dice.nextDouble(0.5, 1.4)).toInt()
                activity += ActivityRecord(at(hour * 60), steps, steps * 42, steps * 72, steps / 3, 88)
            }
            for (tick in 0 until 1440 step 10) {
                val asleep = tick < 410
                heart += Reading(at(tick), (if (asleep) 54 else if (tick in 1020..1130) 112 else 72) + dice.nextInt(-6, 10))
                if (tick % 30 == 0) if (asleep) oxygen += Reading(at(tick), dice.nextInt(94, 100)) else stress += Reading(at(tick), dice.nextInt(18, 62))
            }
            resting += Reading(at(420), 57 + dice.nextInt(-2, 3))
            if (back % 3 == 1) {
                val run = back % 2 == 0
                val length = dice.nextInt(1700, 2900)
                workouts += Workout(at(1030), at(1030) + length, if (run) 2 else 6, if (run) length * 2 else 0, length * 160, length * if (run) 280 else 620, length, 138, 169, 92, listOf(60, 240, 700, 900, 380, 40))
            }
        }
        return HealthDatabase(
            activity = activity.filter { it.t <= now }, heartRate = heart.filter { it.t <= now }, restingHeartRate = resting.filter { it.t <= now },
            oxygen = oxygen.filter { it.t <= now }, stress = stress.filter { it.t <= now }, sleep = sleep.filter { it.t <= now },
            workouts = workouts.filter { it.t <= now }, goals = DailyGoals(7000, 500_000, 5000, 1800, 28_800),
        )
    }
}
