package io.github.matguitarist.apexwatch.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.NightsStay
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import io.github.matguitarist.apexwatch.R
import io.github.matguitarist.apexwatch.core.*
import java.time.LocalTime

private val VitalKind.metric get() = when (this) {
    VitalKind.SleepingHeartRate -> HealthMetric.HeartRate
    VitalKind.RestingHeartRate -> HealthMetric.RestingHeartRate
    VitalKind.Oxygen -> HealthMetric.Oxygen
    VitalKind.Sleep -> HealthMetric.Sleep
}

private val Vital.Status.title get() = when (this) {
    Vital.Status.Below -> R.string.vital_below
    Vital.Status.Usual -> R.string.vital_usual
    Vital.Status.Above -> R.string.vital_above
}

val SleepScore.Level.title get() = when (this) {
    SleepScore.Level.Excellent -> R.string.score_excellent
    SleepScore.Level.Good -> R.string.score_good
    SleepScore.Level.Fair -> R.string.score_fair
    SleepScore.Level.Low -> R.string.score_low
}

/** Last night's measures, each against what is usual for you. */
@Composable
fun VitalsCard(vitals: List<Vital>) = Card {
    CardTitle(Icons.Rounded.NightsStay, stringResource(R.string.last_night))
    val known = vitals.mapNotNull { it.status }
    val out = known.count { it != Vital.Status.Usual }
    Note(when {
        known.isEmpty() -> stringResource(R.string.vitals_learning)
        out == 0 -> stringResource(R.string.vitals_usual)
        out == 1 -> stringResource(R.string.vitals_one_out)
        else -> stringResource(R.string.vitals_out, out)
    })
    for (vital in vitals) Column(Modifier.fillMaxWidth().padding(top = 4.dp).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(4.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(stringResource(if (vital.kind == VitalKind.SleepingHeartRate) R.string.heart_rate_asleep else vital.kind.metric.title), Modifier.weight(1f), style = MaterialTheme.typography.bodyLarge)
            Text(vital.kind.metric.text(vital.value), style = MaterialTheme.typography.titleMedium)
        }
        val status = vital.status
        if (status != null) Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            UsualRangeBar(vital, Modifier.weight(1f))
            Text(
                stringResource(status.title), Modifier.widthIn(min = 80.dp), style = MaterialTheme.typography.bodyMedium,
                color = if (status == Vital.Status.Usual) MaterialTheme.colorScheme.onSurfaceVariant else MaterialTheme.colorScheme.onSurface,
            )
        }
    }
}

/** The usual range as a band in the middle half, and the value as a dot. */
@Composable
private fun UsualRangeBar(vital: Vital, modifier: Modifier) {
    val range = vital.range ?: return
    val track = MaterialTheme.colorScheme.surfaceContainerHighest
    val band = MaterialTheme.colorScheme.primary.copy(alpha = 0.35f)
    val dot = if (vital.status == Vital.Status.Usual) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurface
    val half = (range.endInclusive - range.start) / 2
    val place = (0.5 + (vital.value - range.start - half) / half * 0.25).toFloat()
    Canvas(modifier.height(12.dp)) {
        val thick = 8.dp.toPx()
        val top = (size.height - thick) / 2
        val round = CornerRadius(thick / 2)
        drawRoundRect(track, Offset(0f, top), Size(size.width, thick), round)
        drawRoundRect(band, Offset(size.width / 4, top), Size(size.width / 2, thick), round)
        val r = size.height / 2
        drawCircle(dot, r, Offset((size.width * place).coerceIn(r, size.width - r), r))
    }
}

/** The night's score and the three things it is made of. */
@Composable
fun SleepScoreCard(score: SleepScore, usualBedtime: Double?) = Card {
    CardTitle(Icons.Rounded.Bedtime, stringResource(R.string.sleep_score))
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("${score.total}", Modifier.alignByBaseline(), style = MaterialTheme.typography.displaySmall)
        Text(stringResource(score.level.title), Modifier.alignByBaseline(), style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
    Points(R.string.score_duration, score.duration, 50)
    score.bedtime?.let { Points(R.string.score_bedtime, it, 30) }
    Points(R.string.score_interruptions, score.interruptions, 20)
    if (usualBedtime == null) Note(stringResource(R.string.bedtime_learning))
    else Note(stringResource(R.string.usual_bedtime, clock(LocalTime.of((usualBedtime.toInt() / 60 + 12) % 24, usualBedtime.toInt() % 60))))
}

@Composable
private fun Points(name: Int, points: Int, most: Int) = Column(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, Arrangement.spacedBy(4.dp)) {
    Row {
        Text(stringResource(name), Modifier.weight(1f), style = MaterialTheme.typography.bodyLarge)
        Note(stringResource(R.string.points, points, most))
    }
    val track = MaterialTheme.colorScheme.surfaceContainerHighest
    val fill = MaterialTheme.colorScheme.primary
    Canvas(Modifier.fillMaxWidth().height(8.dp)) {
        val round = CornerRadius(size.height / 2)
        drawRoundRect(track, cornerRadius = round)
        drawRoundRect(fill, size = Size(maxOf(size.height, size.width * points / most), size.height), cornerRadius = round)
    }
}
