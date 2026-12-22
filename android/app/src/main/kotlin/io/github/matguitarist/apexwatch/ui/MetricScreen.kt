package io.github.matguitarist.apexwatch.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import io.github.matguitarist.apexwatch.R
import io.github.matguitarist.apexwatch.core.*
import java.time.LocalDate
import kotlin.math.roundToInt

/** One measure in full, by day, week, month or year. */
@Composable
fun MetricScreen(
    metric: HealthMetric, health: HealthAnalytics, checking: SpotCheck?, canCheck: Boolean,
    onCheck: (SpotCheck) -> Unit, back: () -> Unit, startRange: HealthRange = HealthRange.Week,
) {
    var range by rememberSaveable { mutableStateOf(startRange) }
    var day by rememberSaveable { mutableLongStateOf(LocalDate.now().toEpochDay()) }
    var selected by remember(range, day) { mutableStateOf<Int?>(null) }
    val today = LocalDate.now()
    val date = LocalDate.ofEpochDay(day)
    val span = health.span(range, date)

    Page(stringResource(metric.title), back) {
        Choice(HealthRange.entries.map { it to stringResource(it.title) }, range) { range = it }
        Row(verticalAlignment = Alignment.CenterVertically) {
            fun move(by: Long) {
                val moved = when (range) {
                    HealthRange.Day -> date.plusDays(by)
                    HealthRange.Week -> date.plusDays(7 * by)
                    HealthRange.Month -> date.plusDays(30 * by)
                    HealthRange.Year -> date.plusYears(by)
                }
                day = minOf(moved, today).toEpochDay()
            }
            IconButton({ move(-1) }) { Icon(Icons.AutoMirrored.Rounded.KeyboardArrowLeft, stringResource(R.string.previous)) }
            Text(range.text(span), Modifier.weight(1f), textAlign = androidx.compose.ui.text.style.TextAlign.Center, style = MaterialTheme.typography.titleMedium)
            IconButton({ move(1) }, enabled = date < today) { Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, stringResource(R.string.next)) }
        }
        val night = if (metric == HealthMetric.Sleep && range == HealthRange.Day) health.mainSleep(date) else null
        if (metric == HealthMetric.Sleep && range == HealthRange.Day) Night(night, health)
        else Chart(metric, range, span, health.buckets(metric, range, date), if (range == HealthRange.Day) null else health.goal(metric), health.value(metric, date), selected) { selected = it }

        if (night != null) health.sleepScore(date)?.let { SleepScoreCard(it, health.usualBedtime(date)) }
        if (metric == HealthMetric.Sleep) Stages(health, night?.let(::listOf) ?: health.sessions.filter { range != HealthRange.Day && health.day(it.end) in span.first..span.last })
        Facts(metric, health, date, today)

        val check = when (metric) {
            HealthMetric.HeartRate -> SpotCheck.HeartRate
            HealthMetric.Oxygen -> SpotCheck.Oxygen
            HealthMetric.Stress -> SpotCheck.Stress
            else -> null
        }
        if (check != null) {
            Button({ onCheck(check) }, Modifier.fillMaxWidth(), enabled = canCheck && checking == null) {
                Text(stringResource(if (checking == check) R.string.measuring else R.string.measure_now))
            }
            if (checking == check) LinearProgressIndicator(Modifier.fillMaxWidth())
        }
        if (!metric.isTotal) Note(stringResource(R.string.not_medical))
        if (metric == HealthMetric.Sleep) Note(stringResource(R.string.sleep_note))
    }
}

@Composable
private fun Chart(
    metric: HealthMetric, range: HealthRange, span: DaySpan, buckets: List<HealthBucket>, goal: Double?, dayValue: Double?,
    selected: Int?, onSelect: (Int?) -> Unit,
) = Card {
    if (buckets.isEmpty()) {
        BigValue(if (range == HealthRange.Day && dayValue != null) metric.text(dayValue) else stringResource(R.string.no_data))
        Note(stringResource(R.string.no_data_note))
        return@Card
    }
    val picked = selected?.let { i -> buckets.firstOrNull { b ->
        i == when (range) {
            HealthRange.Day -> b.start.hour
            HealthRange.Year -> java.time.temporal.ChronoUnit.MONTHS.between(span.first, b.start.toLocalDate()).toInt()
            else -> java.time.temporal.ChronoUnit.DAYS.between(span.first, b.start.toLocalDate()).toInt()
        }
    } }
    val value = picked?.value ?: if (range == HealthRange.Day) dayValue ?: buckets.sumOf { it.value } else buckets.map { it.value }.average()
    val note = when {
        picked != null && !metric.isTotal -> stringResource(R.string.picked_range, range.text(picked.start), picked.low.roundToInt(), picked.high.roundToInt())
        picked != null -> range.text(picked.start)
        range == HealthRange.Day && metric.isTotal -> stringResource(R.string.in_total)
        !metric.isTotal -> stringResource(R.string.on_average)
        metric == HealthMetric.Sleep -> stringResource(R.string.a_night_on_average)
        else -> stringResource(R.string.a_day_on_average)
    }
    BigValue(metric.text(value))
    Note(note)
    MetricChart(metric, range, span, buckets, goal, selected, onSelect, "${stringResource(metric.title)}, ${metric.text(value)}, $note")
    Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
        Note(goal?.let { stringResource(R.string.goal_line, metric.text(it)) }.orEmpty())
        Note(stringResource(metric.axisUnit))
    }
}

@Composable
private fun Night(night: SleepSession?, health: HealthAnalytics) = Card {
    if (night == null) {
        BigValue(stringResource(R.string.no_sleep_title))
        Note(stringResource(R.string.no_sleep_note))
        return@Card
    }
    BigValue(duration(night.asleep.toDouble()))
    val hours = stringResource(R.string.from_to, date(health.time(night.start), "Hm"), date(health.time(night.end), "Hm"))
    Note(hours)
    NightChart(night, health, "${stringResource(R.string.sleep)}, ${duration(night.asleep.toDouble())}, $hours")
}

@Composable
private fun Stages(health: HealthAnalytics, sessions: List<SleepSession>) {
    if (sessions.isEmpty()) return
    val nights = sessions.map { health.day(it.end) }.distinct().size
    val total = sessions.sumOf { it.end - it.start }.toFloat()
    Card {
        Text(stringResource(R.string.stages), style = MaterialTheme.typography.titleSmall)
        val seconds = SleepStage.entries.map { stage -> stage to sessions.sumOf { it.seconds(stage) } }
        StageBar(seconds.map { (stage, s) -> stage to s.toFloat() })
        for ((stage, s) in seconds) Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Box(Modifier.size(10.dp).background(stage.color, CircleShape))
            Text(stringResource(stage.title), Modifier.weight(1f))
            Text(duration(s.toDouble() / nights))
            Note(stringResource(R.string.percent, (s / total * 100).roundToInt()), Modifier.widthIn(min = 44.dp))
        }
    }
}

@Composable
private fun Facts(metric: HealthMetric, health: HealthAnalytics, date: LocalDate, today: LocalDate) {
    // Reads every day, so only once per change of the data.
    val best = remember(health, metric) { health.best(metric) }
    val facts = buildList {
        val goal = health.goal(metric)
        if (goal != null) {
            add(stringResource(R.string.daily_goal) to metric.text(goal))
            val days = health.streak(metric, goal, today)
            add(stringResource(R.string.goal_streak) to pluralStringResource(R.plurals.days, days, days))
        }
        best?.let { add(stringResource(R.string.personal_best) to stringResource(R.string.value_on, metric.text(it.value), date(it.date, "dMMMy"))) }
        if (!metric.isTotal) {
            health.readings(metric, date).map { it.v }.takeIf { it.isNotEmpty() }?.let {
                add(stringResource(R.string.lowest) to metric.text(it.min().toDouble()))
                add(stringResource(R.string.highest) to metric.text(it.max().toDouble()))
            }
            health.latest(metric)?.let { add(stringResource(R.string.latest) to "${metric.text(it.v.toDouble())}, ${ago(it.t.toLong()).replaceFirstChar { c -> c.lowercase() }}") }
        }
    }
    if (facts.isNotEmpty()) Card {
        for ((name, value) in facts) Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(16.dp)) {
            Text(name, Modifier.weight(1f), color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(value)
        }
    }
}
