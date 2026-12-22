package io.github.matguitarist.apexwatch.ui

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.FitnessCenter
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import io.github.matguitarist.apexwatch.R
import io.github.matguitarist.apexwatch.core.*
import kotlin.math.roundToInt

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WorkoutsScreen(health: HealthAnalytics?) {
    val workouts = health?.database?.workouts.orEmpty().asReversed()
    if (health == null || workouts.isEmpty()) return Page(stringResource(R.string.workouts)) {
        Card {
            CardTitle(Icons.Rounded.FitnessCenter, stringResource(R.string.no_workouts))
            Note(stringResource(R.string.no_workouts_note))
        }
    }
    Column {
        TopAppBar({ Text(stringResource(R.string.workouts)) }, colors = TopAppBarDefaults.topAppBarColors(containerColor = MaterialTheme.colorScheme.background))
        LazyColumn(contentPadding = PaddingValues(start = 16.dp, end = 16.dp, bottom = 24.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            items(workouts, key = { it.t }) { WorkoutCard(it, health) }
        }
    }
}

/** Tap to see the heart rate zones. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun WorkoutCard(w: Workout, health: HealthAnalytics) {
    var open by rememberSaveable { mutableStateOf(false) }
    val sport = Sport.of(w.sport)
    Card({ open = !open }) {
        CardTitle(sport.icon, stringResource(sport.title))
        Note("${date(health.time(w.t), "EEEEdMMMM")}, ${date(health.time(w.t), "Hm")}")
        FlowRow(horizontalArrangement = Arrangement.spacedBy(24.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Fact(stringResource(R.string.duration), duration(w.sec.toDouble()))
            if (w.cal > 0) Fact(stringResource(R.string.energy), HealthMetric.Energy.text(w.cal / 1000.0))
            if (w.cm > 0) Fact(stringResource(R.string.distance), HealthMetric.Distance.text(w.cm / 100_000.0))
            w.speed()?.let { Fact(stringResource(if (sport.isRide) R.string.average_speed else R.string.average_pace), it) }
            if (w.avgBpm > 0) Fact(stringResource(R.string.average_heart_rate), HealthMetric.HeartRate.text(w.avgBpm.toDouble()))
            if (w.maxBpm > 0) Fact(stringResource(R.string.highest), HealthMetric.HeartRate.text(w.maxBpm.toDouble()))
        }
        val total = w.zones.sum()
        if (open && total > 0) {
            Text(stringResource(R.string.zones), style = MaterialTheme.typography.titleSmall)
            val names = listOf(R.string.zone_easy, R.string.zone_warm_up, R.string.zone_fat_burn, R.string.zone_aerobic, R.string.zone_anaerobic, R.string.zone_maximum)
            w.zones.zip(names).forEach { (seconds, name) ->
                val share = seconds / total.toFloat()
                Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp), androidx.compose.ui.Alignment.CenterVertically) {
                    Text(stringResource(name), Modifier.width(112.dp), style = MaterialTheme.typography.bodyMedium)
                    ShareBar(share, Modifier.weight(1f))
                    Note(stringResource(R.string.percent, (share * 100).roundToInt()), Modifier.widthIn(min = 44.dp))
                }
            }
        }
    }
}

@Composable
private fun Fact(name: String, value: String) = Column {
    Text(name, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    Text(value, style = MaterialTheme.typography.titleMedium)
}
