package io.github.matguitarist.apexwatch.core

import kotlinx.serialization.Serializable

// What the watch records and uploads on 8803. The JSON names are shared with the Mac app
// (Sources/ApexWatchKit/HealthRecords.swift): change both sides or neither.

interface HealthRecord { /** Unix seconds. */ val t: Int }

/** Movement since the previous record. Energy is in cal (1000 to a kcal), distance in cm. */
@Serializable
data class ActivityRecord(override val t: Int, val steps: Int, val cal: Int, val cm: Int, val sec: Int, val bpm: Int) : HealthRecord

/** A heart rate, resting heart rate, oxygen or stress reading. */
@Serializable
data class Reading(override val t: Int, val v: Int) : HealthRecord

/** Top to bottom in the night chart. */
enum class SleepStage(val node: Int) { Awake(2), Rem(3), Light(4), Deep(5) }

/** A change of sleep stage, which lasts until the next mark. Other nodes only end the one before. */
@Serializable
data class SleepMark(override val t: Int, val node: Int) : HealthRecord {
    val stage: SleepStage? get() = SleepStage.entries.firstOrNull { it.node == node }
}

@Serializable
data class Workout(
    override val t: Int, val end: Int, val sport: Int, val steps: Int, val cal: Int, val cm: Int, val sec: Int,
    val avgBpm: Int, val maxBpm: Int, val minBpm: Int,
    /** Time in each heart rate zone, easy to maximum; only the shares count. */
    val zones: List<Int>,
) : HealthRecord

/** The running totals the watch shows for one of its days ("2026-12-21"). */
@Serializable
data class DayTotal(val day: String, val steps: Int, val cal: Int, val cm: Int, val sec: Int) {
    companion object {
        /** Message 40. */
        fun from(day: String, frame: EAFrame) = frame.fields.let { DayTotal(day, it[1], it[2], it[3], it[4]) }
    }
}

/** The records of one 8803 frame. */
sealed interface HealthHistory {
    data class Activity(val records: List<ActivityRecord>) : HealthHistory
    data class Sleep(val records: List<SleepMark>) : HealthHistory
    data class HeartRate(val records: List<Reading>) : HealthHistory
    data class Workouts(val records: List<Workout>) : HealthHistory
    data class Oxygen(val records: List<Reading>) : HealthHistory
    data class Stress(val records: List<Reading>) : HealthHistory
    data class RestingHeartRate(val records: List<Reading>) : HealthHistory
    /** GPS, cadence, pace and others: kept in the journal, not shown. */
    data class Other(val id: Int) : HealthHistory

    companion object {
        fun from(frame: EAFrame): HealthHistory? {
            if (frame.id !in 3001..3999) return null
            val rows = Protobuf.decode(frame.payload).filter { it.number == 2 }.mapNotNull { it.bytes }.map(::Fields)
            // The watch marks a bad record with the highest time, which also overflows an Int here.
            fun good(t: Int) = t in 1 until Int.MAX_VALUE
            fun readings(range: IntRange) = rows.filter { good(it[1]) && it[2] in range }.map { Reading(it[1], it[2]) }
            return when (frame.id) {
                3001 -> Activity(rows.filter { good(it[1]) }.map { ActivityRecord(it[1], it[2], it[3], it[4], it[5], it[6]) })
                3002 -> Sleep(rows.filter { good(it[1]) }.map { SleepMark(it[1], it[2]) })
                3003 -> HeartRate(readings(1..255))
                3005 -> Workouts(rows.filter { good(it[2]) && good(it[3]) && it[3] >= it[2] }.map { f ->
                    Workout(f[2], f[3], f[1], f[4], f[5], f[6], f[7], f[14], f[21], f[22], (8..13).map { f[it] })
                })
                3006 -> Oxygen(readings(1..100))
                3007 -> Stress(readings(1..100))
                3010 -> RestingHeartRate(readings(1..255))
                else -> Other(frame.id)
            }
        }

        /** Tells the watch the frame is safe, and the watch then forgets it. Save first. */
        fun acknowledgement(frame: EAFrame) = EAFrame(3000) { number(1, frame.id); number(2, frame.fields[1]) }

        /** Activity, sleep, heart rate, GPS, workouts, oxygen, stress, cadence, pace, resting heart rate. */
        val kinds = 1..10
        fun request(kind: Int) = EAFrame(29) { number(kind, kind) }
    }
}

/** A reading people start from the app (message 48), with its result (message 2009). */
enum class SpotCheck(val code: Int) {
    HeartRate(1), Stress(2), Oxygen(3);

    sealed interface Result { data object Started : Result; data object Failed : Result; data class Value(val v: Int) : Result }

    val startFrame get() = EAFrame(48) { number(1, code); number(2, 1) }

    fun result(frame: EAFrame): Result? {
        val f = frame.fields
        if (frame.id != 2009 || f[1] != code) return null
        return when {
            f[3] == 2 -> Result.Started
            f[3] == 1 && f[2] > 0 -> Result.Value(f[2])
            else -> Result.Failed
        }
    }
}
