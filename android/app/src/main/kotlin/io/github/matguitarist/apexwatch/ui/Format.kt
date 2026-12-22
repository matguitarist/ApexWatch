package io.github.matguitarist.apexwatch.ui

import android.text.format.DateUtils
import androidx.annotation.StringRes
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.DirectionsBike
import androidx.compose.material.icons.automirrored.rounded.DirectionsRun
import androidx.compose.material.icons.automirrored.rounded.DirectionsWalk
import androidx.compose.material.icons.rounded.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.res.stringResource
import androidx.compose.material3.MaterialTheme
import io.github.matguitarist.apexwatch.R
import io.github.matguitarist.apexwatch.core.*
import java.text.NumberFormat
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.roundToInt

val HealthMetric.title: Int @StringRes get() = when (this) {
    HealthMetric.Steps -> R.string.steps
    HealthMetric.Energy -> R.string.energy
    HealthMetric.Distance -> R.string.distance
    HealthMetric.ActiveTime -> R.string.active_time
    HealthMetric.HeartRate -> R.string.heart_rate
    HealthMetric.RestingHeartRate -> R.string.resting_heart_rate
    HealthMetric.Oxygen -> R.string.oxygen
    HealthMetric.Stress -> R.string.stress
    HealthMetric.Sleep -> R.string.sleep
}

val HealthMetric.icon: ImageVector get() = when (this) {
    HealthMetric.Steps -> Icons.AutoMirrored.Rounded.DirectionsWalk
    HealthMetric.Energy -> Icons.Rounded.LocalFireDepartment
    HealthMetric.Distance -> Icons.Rounded.Route
    HealthMetric.ActiveTime -> Icons.Rounded.Timer
    HealthMetric.HeartRate -> Icons.Rounded.Favorite
    HealthMetric.RestingHeartRate -> Icons.Rounded.MonitorHeart
    HealthMetric.Oxygen -> Icons.Rounded.Air
    HealthMetric.Stress -> Icons.Rounded.Psychology
    HealthMetric.Sleep -> Icons.Rounded.Bedtime
}

val locale: Locale @Composable get() = LocalConfiguration.current.locales[0]

@Composable fun number(value: Double, digits: Int = 0): String = NumberFormat.getInstance(locale).apply {
    minimumFractionDigits = digits
    maximumFractionDigits = digits
}.format(value)

/** A value with its unit: "8,412", "312 kcal", "7 h 12 min". */
@Composable fun HealthMetric.text(value: Double): String = when (this) {
    HealthMetric.Steps, HealthMetric.Stress -> number(value)
    HealthMetric.Energy -> stringResource(R.string.kcal, number(value))
    HealthMetric.Distance -> stringResource(R.string.km, number(value, 1))
    HealthMetric.ActiveTime -> duration(value * 60)
    HealthMetric.HeartRate, HealthMetric.RestingHeartRate -> stringResource(R.string.bpm, value.roundToInt())
    HealthMetric.Oxygen -> stringResource(R.string.percent, value.roundToInt())
    HealthMetric.Sleep -> duration(value)
}

@Composable fun duration(seconds: Double): String {
    val minutes = (seconds / 60).roundToInt()
    return when {
        minutes < 60 -> stringResource(R.string.minutes, minutes)
        minutes % 60 == 0 -> stringResource(R.string.hours, minutes / 60)
        else -> stringResource(R.string.hours_minutes, minutes / 60, minutes % 60)
    }
}

/** The number on a chart's axis: hours for sleep, the plain value for the rest. */
fun HealthMetric.plotted(value: Double) = if (this == HealthMetric.Sleep) value / 3600 else value

val HealthMetric.axisUnit: Int @StringRes get() = when (this) {
    HealthMetric.Steps -> R.string.unit_steps
    HealthMetric.Energy -> R.string.unit_kcal
    HealthMetric.Distance -> R.string.unit_km
    HealthMetric.ActiveTime -> R.string.unit_min
    HealthMetric.HeartRate, HealthMetric.RestingHeartRate -> R.string.unit_bpm
    HealthMetric.Oxygen -> R.string.unit_percent
    HealthMetric.Stress -> R.string.unit_stress
    HealthMetric.Sleep -> R.string.unit_hours
}

val HealthRange.title: Int @StringRes get() = when (this) {
    HealthRange.Day -> R.string.day
    HealthRange.Week -> R.string.week
    HealthRange.Month -> R.string.month
    HealthRange.Year -> R.string.year
}

/** A date in the language's own order, from a skeleton such as "dMMM". */
@Composable fun date(value: LocalDateTime, skeleton: String): String =
    value.format(DateTimeFormatter.ofPattern(android.text.format.DateFormat.getBestDateTimePattern(locale, skeleton), locale))
@Composable fun date(value: LocalDate, skeleton: String) = date(value.atStartOfDay(), skeleton)

@Composable fun HealthRange.text(span: DaySpan): String = when (this) {
    HealthRange.Day -> date(span.first, "EEEEdMMMM")
    HealthRange.Week, HealthRange.Month -> "${date(span.first, "dMMM")} – ${date(span.last, "dMMM")}"
    HealthRange.Year -> "${date(span.first, "MMMy")} – ${date(span.last, "MMMy")}"
}

/** What one bar covers. */
@Composable fun HealthRange.text(bucket: LocalDateTime): String = when (this) {
    HealthRange.Day -> date(bucket, "Hm")
    HealthRange.Week, HealthRange.Month -> date(bucket, "EEEdMMM")
    HealthRange.Year -> date(bucket, "MMMMy")
}

fun ago(seconds: Long): String = DateUtils.getRelativeTimeSpanString(seconds * 1000, System.currentTimeMillis(), DateUtils.MINUTE_IN_MILLIS).toString()

val SleepStage.title: Int @StringRes get() = when (this) {
    SleepStage.Awake -> R.string.awake
    SleepStage.Rem -> R.string.rem
    SleepStage.Light -> R.string.light
    SleepStage.Deep -> R.string.deep
}

/** The accent, stronger as sleep gets deeper. */
val SleepStage.color: Color @Composable get() = MaterialTheme.colorScheme.let {
    when (this) {
        SleepStage.Awake -> it.outline
        SleepStage.Rem -> it.primary.copy(alpha = 0.35f)
        SleepStage.Light -> it.primary.copy(alpha = 0.65f)
        SleepStage.Deep -> it.primary
    }
}

val Sport.title: Int @StringRes get() = when (this) {
    Sport.OutdoorWalk -> R.string.sport_outdoor_walk
    Sport.OutdoorRun -> R.string.sport_outdoor_run
    Sport.Hike -> R.string.sport_hike
    Sport.Climbing -> R.string.sport_climbing
    Sport.TrailRun -> R.string.sport_trail_run
    Sport.Cycling -> R.string.sport_cycling
    Sport.OutdoorSwim -> R.string.sport_outdoor_swim
    Sport.IndoorWalk -> R.string.sport_indoor_walk
    Sport.IndoorRun -> R.string.sport_indoor_run
    Sport.IndoorCycling -> R.string.sport_indoor_cycling
    Sport.Elliptical -> R.string.sport_elliptical
    Sport.Yoga -> R.string.sport_yoga
    Sport.Rowing -> R.string.sport_rowing
    Sport.PoolSwim -> R.string.sport_pool_swim
    Sport.Hiit -> R.string.sport_hiit
    Sport.Strength -> R.string.sport_strength
    Sport.Stairs -> R.string.sport_stairs
    Sport.Pilates -> R.string.sport_pilates
    Sport.Dance -> R.string.sport_dance
    Sport.MartialArts -> R.string.sport_martial_arts
    Sport.Soccer -> R.string.sport_soccer
    Sport.Basketball -> R.string.sport_basketball
    Sport.Volleyball -> R.string.sport_volleyball
    Sport.Badminton -> R.string.sport_badminton
    Sport.TableTennis -> R.string.sport_table_tennis
    Sport.Skiing -> R.string.sport_skiing
    Sport.Hockey -> R.string.sport_hockey
    Sport.Skating -> R.string.sport_skating
    Sport.JumpRope -> R.string.sport_jump_rope
    Sport.Tennis -> R.string.sport_tennis
    Sport.Baseball -> R.string.sport_baseball
    Sport.Golf -> R.string.sport_golf
    Sport.Other -> R.string.sport_other
}

val Sport.icon: ImageVector get() = when (this) {
    Sport.OutdoorWalk, Sport.IndoorWalk -> Icons.AutoMirrored.Rounded.DirectionsWalk
    Sport.OutdoorRun, Sport.IndoorRun, Sport.TrailRun -> Icons.AutoMirrored.Rounded.DirectionsRun
    Sport.Cycling, Sport.IndoorCycling -> Icons.AutoMirrored.Rounded.DirectionsBike
    Sport.Hike, Sport.Climbing -> Icons.Rounded.Hiking
    Sport.OutdoorSwim, Sport.PoolSwim -> Icons.Rounded.Pool
    Sport.Yoga, Sport.Pilates -> Icons.Rounded.SelfImprovement
    Sport.Rowing -> Icons.Rounded.Rowing
    Sport.Stairs -> Icons.Rounded.Stairs
    else -> Icons.Rounded.FitnessCenter
}

/** km/h on a bike, min/km on foot; null when too short to tell. */
@Composable fun Workout.speed(): String? {
    if (cm < 50_000 || sec <= 0) return null
    val km = cm / 100_000.0
    if (Sport.of(sport).isRide) return stringResource(R.string.km_per_hour, number(km * 3600 / sec, 1))
    val pace = (sec / km).toInt()
    return stringResource(R.string.per_km, pace / 60, pace % 60)
}
