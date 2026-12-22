package io.github.matguitarist.apexwatch.core

import java.time.LocalDate
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt
import kotlin.math.sqrt

// The Kotlin twin of HealthInsights.swift, held to shared/insight-cases.json.

/**
 * How good a night was, out of 100: how long you slept (50), how steady your bedtime is (30, null until
 * there are three earlier nights to compare with), and how much you were awake (20).
 */
data class SleepScore(val duration: Int, val bedtime: Int?, val interruptions: Int) {
    enum class Level { Excellent, Good, Fair, Low }

    val total get() = if (bedtime == null) ((duration + interruptions) / 70.0 * 100).roundToInt() else duration + bedtime + interruptions
    val level get() = when {
        total >= 85 -> Level.Excellent
        total >= 70 -> Level.Good
        total >= 50 -> Level.Fair
        else -> Level.Low
    }
}

/** Differences smaller than [margin] are never out of the ordinary. */
enum class VitalKind(val margin: Double) { SleepingHeartRate(3.0), RestingHeartRate(3.0), Oxygen(1.0), Sleep(2700.0) }

/** Last night's value next to what is usual for you: null until there are seven earlier nights. */
data class Vital(val kind: VitalKind, val value: Double, val range: ClosedFloatingPointRange<Double>?) {
    enum class Status { Below, Usual, Above }

    val status get() = range?.let { if (value < it.start) Status.Below else if (value > it.endInclusive) Status.Above else Status.Usual }
}

data class BestDay(val date: LocalDate, val value: Double)

private fun earlier(count: Long, date: LocalDate) = (1L..count).map(date::minusDays)

/** The score of the night that ended on [date]. */
fun HealthAnalytics.sleepScore(date: LocalDate): SleepScore? {
    val night = mainSleep(date) ?: return null
    val slept = night.asleep / (goal(HealthMetric.Sleep) ?: 28_800.0)
    val awake = night.seconds(SleepStage.Awake) / 60.0
    val off = usualBedtime(date)?.let { abs(bedtime(night) - it) }
    return SleepScore(
        duration = (50 * ((slept - 0.4) / 0.6).coerceIn(0.0, 1.0)).roundToInt(),
        bedtime = off?.let { (30 * (1 - (it - 30) / 120).coerceIn(0.0, 1.0)).roundToInt() },
        interruptions = (20 * (1 - (awake - 10) / 60).coerceIn(0.0, 1.0)).roundToInt(),
    )
}

/** The middle bedtime of the 13 nights before, in minutes after noon. */
fun HealthAnalytics.usualBedtime(date: LocalDate): Double? {
    val times = earlier(13, date).mapNotNull { mainSleep(it)?.let(::bedtime) }.sorted()
    return if (times.size < 3) null else (times[(times.size - 1) / 2] + times[times.size / 2]) / 2
}

/** Minutes after noon, so an evening and the small hours follow each other. */
private fun HealthAnalytics.bedtime(night: SleepSession) = time(night.start).let { (it.hour * 60 + it.minute + 720) % 1440 }.toDouble()

/** The night that ended on [date], each value next to the usual range of the 28 days before. */
fun HealthAnalytics.vitals(date: LocalDate): List<Vital> = VitalKind.entries.mapNotNull { kind ->
    val value = vital(kind, date) ?: return@mapNotNull null
    val values = earlier(28, date).mapNotNull { vital(kind, it) }
    if (values.size < 7) return@mapNotNull Vital(kind, value, null)
    val mean = values.average()
    val width = max(1.5 * sqrt(values.sumOf { (it - mean) * (it - mean) } / values.size), kind.margin)
    Vital(kind, value, (mean - width)..(mean + width))
}

private fun HealthAnalytics.vital(kind: VitalKind, date: LocalDate): Double? {
    if (kind == VitalKind.RestingHeartRate) return value(HealthMetric.RestingHeartRate, date)
    val night = mainSleep(date) ?: return null
    fun average(metric: HealthMetric) = readings(metric, night.start, night.end).takeIf { it.size >= 3 }?.map { it.v }?.average()
    return when (kind) {
        VitalKind.SleepingHeartRate -> average(HealthMetric.HeartRate)
        VitalKind.Oxygen -> average(HealthMetric.Oxygen)
        else -> night.asleep.toDouble()
    }
}

/** The day with the most of something that adds up; the first one when days tie. */
fun HealthAnalytics.best(metric: HealthMetric): BestDay? {
    if (!metric.isTotal) return null
    val edges = with(database) {
        listOfNotNull(activity.firstOrNull()?.t, activity.lastOrNull()?.t, sessions.firstOrNull()?.end, sessions.lastOrNull()?.end).map(::day) +
            listOfNotNull(totals.firstOrNull(), totals.lastOrNull()).map { LocalDate.parse(it.day) }
    }
    var day = edges.minOrNull() ?: return null
    val last = edges.max()
    var best: BestDay? = null
    while (day <= last) {
        val value = value(metric, day)
        if (value != null && value > (best?.value ?: 0.0)) best = BestDay(day, value)
        day = day.plusDays(1)
    }
    return best
}
