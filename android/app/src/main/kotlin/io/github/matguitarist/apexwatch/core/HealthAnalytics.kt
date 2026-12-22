package io.github.matguitarist.apexwatch.core

import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId

enum class HealthMetric(val isTotal: Boolean) {
    Steps(true), Energy(true), Distance(true), ActiveTime(true),
    HeartRate(false), RestingHeartRate(false), Oxygen(false), Stress(false), Sleep(true),
}

enum class HealthRange { Day, Week, Month, Year }

/** One bar or point of a chart. Totals carry their sum; readings their average, with the lowest and highest. */
data class HealthBucket(val start: LocalDateTime, val value: Double, val low: Double, val high: Double)

data class SleepSegment(val start: Int, val end: Int, val stage: SleepStage) { val seconds get() = end - start }

/** One stretch of sleep, filed under the day it ends. */
data class SleepSession(val segments: List<SleepSegment>) {
    val start get() = segments.first().start
    val end get() = segments.last().end
    val asleep get() = segments.filter { it.stage != SleepStage.Awake }.sumOf { it.seconds }
    fun seconds(stage: SleepStage) = segments.filter { it.stage == stage }.sumOf { it.seconds }
}

/** The last seven full days next to the seven before. */
data class HealthTrend(val metric: HealthMetric, val recent: Double, val previous: Double) {
    val change get() = if (previous > 0) (recent - previous) / previous else 0.0
}

/** The days of a range: the day, or the 7 days, 30 days or 12 months that end with it. */
data class DaySpan(val first: LocalDate, val last: LocalDate)

/** Answers questions about a database. The time zone is a parameter so tests can fix it. */
class HealthAnalytics(val database: HealthDatabase, private val zone: ZoneId = ZoneId.systemDefault()) {
    /** Every stretch of sleep, oldest first. */
    val sessions = sessions(database.sleep)
    private val totals = database.totals.associateBy { it.day }
    private val sleepByDay = sessions.groupBy { day(it.end) }

    fun day(t: Int): LocalDate = Instant.ofEpochSecond(t.toLong()).atZone(zone).toLocalDate()
    fun time(t: Int): LocalDateTime = Instant.ofEpochSecond(t.toLong()).atZone(zone).toLocalDateTime()

    /** The day's total, or average for readings. null when nothing was recorded. */
    fun value(metric: HealthMetric, date: LocalDate): Double? {
        if (metric == HealthMetric.Sleep) return sleepByDay[date]?.sumOf { it.asleep }?.toDouble()
        val bucket = bucket(metric, date.atStartOfDay(), date.plusDays(1).atStartOfDay())
        val total = totals[date.toString()]
        if (!metric.isTotal || total == null) return bucket?.value
        // The watch may still hold part of the day's records, so the larger number is the true one.
        return maxOf(bucket?.value ?: 0.0, amount(metric, total.steps, total.cal, total.cm, total.sec))
    }

    fun readings(metric: HealthMetric, date: LocalDate) =
        all(metric).between(date.atStartOfDay(), date.plusDays(1).atStartOfDay())

    fun readings(metric: HealthMetric, from: Int, to: Int) = all(metric).let { it.subList(it.first(from), maxOf(it.first(from), it.first(to))) }

    fun latest(metric: HealthMetric) = all(metric).lastOrNull()

    fun span(range: HealthRange, date: LocalDate) = when (range) {
        HealthRange.Day -> DaySpan(date, date)
        HealthRange.Week -> DaySpan(date.minusDays(6), date)
        HealthRange.Month -> DaySpan(date.minusDays(29), date)
        HealthRange.Year -> date.withDayOfMonth(1).let { DaySpan(it.minusMonths(11), it.plusMonths(1).minusDays(1)) }
    }

    /** Hours of a day, days of a week or month, months of a year (as the average day). Empty ones are left out. */
    fun buckets(metric: HealthMetric, range: HealthRange, date: LocalDate): List<HealthBucket> {
        val span = span(range, date)
        fun days(from: LocalDate, to: LocalDate) = generateSequence(from) { it.plusDays(1) }.takeWhile { it <= to }
        return when (range) {
            HealthRange.Day -> (0L..23L).mapNotNull { h ->
                val start = date.atStartOfDay().plusHours(h)
                bucket(metric, start, start.plusHours(1))
            }
            HealthRange.Week, HealthRange.Month -> days(span.first, span.last).mapNotNull { day ->
                val value = value(metric, day) ?: return@mapNotNull null
                val b = if (metric.isTotal) null else bucket(metric, day.atStartOfDay(), day.plusDays(1).atStartOfDay())
                HealthBucket(day.atStartOfDay(), value, b?.low ?: value, b?.high ?: value)
            }.toList()
            HealthRange.Year -> (0L..11L).mapNotNull { m ->
                val first = span.first.plusMonths(m)
                val values = days(first, first.plusMonths(1).minusDays(1)).mapNotNull { value(metric, it) }.toList()
                if (values.isEmpty()) null else HealthBucket(first.atStartOfDay(), values.average(), values.min(), values.max())
            }
        }
    }

    /** Needs three days with data in each week. */
    fun trend(metric: HealthMetric, today: LocalDate): HealthTrend? {
        fun average(daysAgo: LongRange) = daysAgo.mapNotNull { value(metric, today.minusDays(it)) }.takeIf { it.size >= 3 }?.average()
        return HealthTrend(metric, average(1L..7L) ?: return null, average(8L..14L) ?: return null)
    }

    /** Days in a row that reached the goal. Today counts once it is reached, and never breaks the streak. */
    fun streak(metric: HealthMetric, goal: Double, today: LocalDate): Int {
        if (goal <= 0) return 0
        fun reached(day: LocalDate) = (value(metric, day) ?: 0.0) >= goal
        return (if (reached(today)) 1 else 0) + generateSequence(today.minusDays(1)) { it.minusDays(1) }.takeWhile(::reached).count()
    }

    fun goal(metric: HealthMetric): Double? {
        val g = database.goals ?: return null
        return when (metric) {
            HealthMetric.Steps -> g.steps.toDouble()
            HealthMetric.Energy -> g.calories / 1000.0
            HealthMetric.Distance -> g.distanceMeters / 1000.0
            HealthMetric.ActiveTime -> g.sportSeconds / 60.0
            HealthMetric.Sleep -> g.sleepSeconds.toDouble()
            else -> 0.0
        }.takeIf { it > 0 }
    }

    /** The day's longest stretch of sleep. */
    fun mainSleep(date: LocalDate) = sleepByDay[date]?.maxByOrNull { it.asleep }

    /** Steps, kcal, km and minutes. */
    private fun amount(metric: HealthMetric, steps: Int, cal: Int, cm: Int, sec: Int) = when (metric) {
        HealthMetric.Steps -> steps.toDouble()
        HealthMetric.Energy -> cal / 1000.0
        HealthMetric.Distance -> cm / 100_000.0
        HealthMetric.ActiveTime -> sec / 60.0
        else -> 0.0
    }

    private fun all(metric: HealthMetric) = when (metric) {
        HealthMetric.HeartRate -> database.heartRate
        HealthMetric.RestingHeartRate -> database.restingHeartRate
        HealthMetric.Oxygen -> database.oxygen
        HealthMetric.Stress -> database.stress
        else -> emptyList()
    }

    private fun bucket(metric: HealthMetric, from: LocalDateTime, to: LocalDateTime): HealthBucket? {
        if (metric.isTotal) {
            val records = database.activity.between(from, to).ifEmpty { return null }
            val sum = records.sumOf { amount(metric, it.steps, it.cal, it.cm, it.sec) }
            return HealthBucket(from, sum, sum, sum)
        }
        val values = all(metric).between(from, to).map { it.v }.ifEmpty { return null }
        return HealthBucket(from, values.average(), values.min().toDouble(), values.max().toDouble())
    }

    /** Records are sorted, so the edges are found by halving. */
    private fun <R : HealthRecord> List<R>.between(from: LocalDateTime, to: LocalDateTime): List<R> {
        val start = first(from.atZone(zone).toEpochSecond().toInt())
        return subList(start, maxOf(start, first(to.atZone(zone).toEpochSecond().toInt())))
    }

    private fun List<HealthRecord>.first(at: Int): Int {
        var low = 0
        var high = size
        while (low < high) {
            val middle = (low + high) / 2
            if (this[middle].t < at) low = middle + 1 else high = middle
        }
        return low
    }

    companion object {
        /** Longer than any real stage: the watch lost the mark that ends it. */
        private const val LONGEST_STAGE = 4 * 3600
        /** The watch's own app joins sleep broken by less than an hour. */
        private const val LONGEST_BREAK = 3600

        fun sessions(marks: List<SleepMark>): List<SleepSession> {
            val sessions = mutableListOf<MutableList<SleepSegment>>()
            for ((mark, next) in marks.zipWithNext()) {
                val stage = mark.stage ?: continue
                if (next.t - mark.t > LONGEST_STAGE) continue
                val segment = SleepSegment(mark.t, next.t, stage)
                val last = sessions.lastOrNull()
                if (last != null && segment.start - last.last().end <= LONGEST_BREAK) last += segment else sessions += mutableListOf(segment)
            }
            return sessions.map(::SleepSession).filter { it.asleep > 0 }
        }
    }
}
