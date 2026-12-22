package io.github.matguitarist.apexwatch.ui

import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.TrendingUp
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import io.github.matguitarist.apexwatch.R
import io.github.matguitarist.apexwatch.ble.LinkState
import io.github.matguitarist.apexwatch.core.*
import io.github.matguitarist.apexwatch.watch.WatchState
import io.github.matguitarist.apexwatch.watch.text
import java.time.LocalDate
import kotlin.math.roundToInt

@Composable
fun SummaryScreen(
    health: HealthAnalytics?, link: LinkState, state: WatchState, lastSync: Long,
    onConnect: () -> Unit, onSync: () -> Unit, onMonitor: () -> Unit, open: (HealthMetric) -> Unit, openWorkouts: () -> Unit,
) {
    val today = LocalDate.now()
    Page(stringResource(R.string.summary), actions = {
        if (state.syncing != null) CircularProgressIndicator({ state.syncing }, Modifier.padding(12.dp).size(24.dp))
        else if (link == LinkState.Ready) IconButton(onSync) { Icon(Icons.Rounded.Sync, stringResource(R.string.sync)) }
    }) {
        Note(if (lastSync == 0L) date(today, "EEEEdMMMM") else stringResource(R.string.date_synced, date(today, "EEEEdMMMM"), ago(lastSync / 1000).replaceFirstChar { it.lowercase() }))
        if (link != LinkState.Ready) ConnectCard(link, onConnect)
        else if (state.monitoring?.isOff == true) Card {
            CardTitle(Icons.Rounded.MonitorHeart, stringResource(R.string.monitoring_off_title))
            Note(stringResource(R.string.monitoring_off_note))
            Button(onMonitor) { Text(stringResource(R.string.turn_on)) }
        }
        if (health == null) return@Page
        if (health.database.isEmpty) {
            Card {
                CardTitle(Icons.Rounded.Favorite, stringResource(R.string.no_health_title))
                Note(stringResource(R.string.no_health_note))
            }
            return@Page
        }
        Rings(health, today, open)
        for ((a, b) in listOf(HealthMetric.HeartRate to HealthMetric.Sleep, HealthMetric.RestingHeartRate to HealthMetric.Oxygen)) {
            Row(Modifier.height(IntrinsicSize.Max), Arrangement.spacedBy(12.dp)) {
                MetricCard(health, a, today, Modifier.weight(1f).fillMaxHeight(), open)
                MetricCard(health, b, today, Modifier.weight(1f).fillMaxHeight(), open)
            }
        }
        Row(Modifier.height(IntrinsicSize.Max), Arrangement.spacedBy(12.dp)) {
            MetricCard(health, HealthMetric.Stress, today, Modifier.weight(1f).fillMaxHeight(), open)
            Card(openWorkouts, Modifier.weight(1f).fillMaxHeight()) {
                val last = health.database.workouts.lastOrNull()
                CardTitle(last?.let { Sport.of(it.sport).icon } ?: Icons.Rounded.FitnessCenter, stringResource(R.string.last_workout))
                if (last == null) Note(stringResource(R.string.no_workouts)) else {
                    BigValue(duration(last.sec.toDouble()))
                    Note(stringResource(Sport.of(last.sport).title))
                    Note(ago(last.t.toLong()))
                }
            }
        }
        val vitals = remember(health, today) { health.vitals(today) }
        if (vitals.isNotEmpty()) VitalsCard(vitals)
        Trends(health, today)
        Note(stringResource(R.string.not_medical))
    }
}

@Composable
fun ConnectCard(link: LinkState, onConnect: () -> Unit) = Card {
    CardTitle(Icons.Rounded.Watch, stringResource(link.text))
    val waiting = link == LinkState.Searching || link == LinkState.Connecting
    Note(stringResource(when (link) {
        LinkState.BluetoothOff -> R.string.connect_bluetooth_note
        LinkState.Connecting -> R.string.connect_waiting_note
        else -> R.string.connect_note
    }))
    if (waiting) LinearProgressIndicator(Modifier.fillMaxWidth())
    else if (link != LinkState.BluetoothOff) Button(onConnect) { Text(stringResource(R.string.connect)) }
}

@Composable
private fun Rings(health: HealthAnalytics, today: LocalDate, open: (HealthMetric) -> Unit) = Card {
    val metrics = listOf(HealthMetric.Steps, HealthMetric.Energy, HealthMetric.ActiveTime, HealthMetric.Distance)
    val shares = metrics.map { m -> health.goal(m)?.let { ((health.value(m, today) ?: 0.0) / it).toFloat() } ?: 0f }
    val spoken = metrics.take(3).mapIndexed { i, m -> stringResource(m.title) + " " + stringResource(R.string.percent, (shares[i] * 100).roundToInt()) }
    Row(horizontalArrangement = Arrangement.spacedBy(16.dp), verticalAlignment = Alignment.CenterVertically) {
        GoalRings(shares.take(3), spoken.joinToString(", "), Modifier.size(124.dp))
        Column {
            for (m in metrics) TextButton({ open(m) }, Modifier.fillMaxWidth(), contentPadding = PaddingValues(horizontal = 4.dp)) {
                Icon(m.icon, null, Modifier.size(20.dp))
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Row {
                        Text(m.text(health.value(m, today) ?: 0.0), Modifier.alignByBaseline(), style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onSurface)
                        health.goal(m)?.let {
                            Text(" / " + m.text(it), Modifier.alignByBaseline(), maxLines = 1, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                    Text(stringResource(m.title), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
    }
}

@Composable
private fun MetricCard(health: HealthAnalytics, metric: HealthMetric, today: LocalDate, modifier: Modifier, open: (HealthMetric) -> Unit) = Card({ open(metric) }, modifier) {
    CardTitle(metric.icon, stringResource(metric.title))
    val latest = health.latest(metric)
    val night = if (metric == HealthMetric.Sleep) health.mainSleep(today) else null
    when {
        night != null -> {
            BigValue(duration(night.asleep.toDouble()))
            health.sleepScore(today)?.let { Text(stringResource(R.string.score_note, it.total, stringResource(it.level.title).lowercase()), style = MaterialTheme.typography.bodyMedium) }
            StageBar(SleepStage.entries.map { it to night.seconds(it).toFloat() })
            Note(stringResource(R.string.from_to, date(health.time(night.start), "Hm"), date(health.time(night.end), "Hm")))
        }
        latest != null -> {
            BigValue(metric.text(latest.v.toDouble()))
            Note(ago(latest.t.toLong()))
            Spacer(Modifier.weight(1f))
            WeekBars((6L downTo 0L).map { health.value(metric, today.minusDays(it)) })
        }
        else -> Note(stringResource(if (metric == HealthMetric.Sleep) R.string.no_sleep_last_night else R.string.no_readings))
    }
}

@Composable
private fun Trends(health: HealthAnalytics, today: LocalDate) {
    val trends = listOf(HealthMetric.Steps, HealthMetric.ActiveTime, HealthMetric.Sleep, HealthMetric.RestingHeartRate, HealthMetric.Stress).mapNotNull { health.trend(it, today) }
    if (trends.isEmpty()) return
    Card {
        CardTitle(Icons.AutoMirrored.Rounded.TrendingUp, stringResource(R.string.last_7_days))
        for (t in trends) Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(stringResource(t.metric.title), style = MaterialTheme.typography.bodyLarge)
                Note(stringResource(R.string.trend_was, t.metric.text(t.recent), t.metric.text(t.previous)))
            }
            val percent = (t.change * 100).roundToInt()
            Text((if (percent > 0) "+" else "") + stringResource(R.string.percent, percent), style = MaterialTheme.typography.titleMedium)
        }
    }
}
