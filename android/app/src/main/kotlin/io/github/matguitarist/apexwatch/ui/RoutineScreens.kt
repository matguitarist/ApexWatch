package io.github.matguitarist.apexwatch.ui

import android.text.format.DateFormat
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import io.github.matguitarist.apexwatch.R
import io.github.matguitarist.apexwatch.core.*
import io.github.matguitarist.apexwatch.watch.Watch
import io.github.matguitarist.apexwatch.watch.WatchState
import java.time.DayOfWeek
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle
import java.time.temporal.WeekFields

@Composable
fun clock(time: LocalTime): String {
    val pattern = if (DateFormat.is24HourFormat(LocalContext.current)) "HH:mm" else "h:mm a"
    return time.format(DateTimeFormatter.ofPattern(pattern, locale))
}

private fun DayOfWeek.bit() = 1 shl (value % 7)

@Composable
private fun weekdays(): List<DayOfWeek> {
    val first = WeekFields.of(locale).firstDayOfWeek
    return (0L..6L).map(first::plus)
}

@Composable
private fun days(days: Int): String = when (days) {
    0 -> stringResource(R.string.alarm_once)
    EVERY_DAY -> stringResource(R.string.every_day)
    0b0111110 -> stringResource(R.string.weekdays)
    else -> weekdays().filter { days and it.bit() != 0 }.map { it.getDisplayName(TextStyle.SHORT, locale) }.joinToString(", ")
}

@Composable
fun AlarmsScreen(watch: Watch, state: WatchState, ready: Boolean, back: () -> Unit, startNew: Boolean = false) {
    var editing by remember { mutableStateOf(if (startNew) Alarm() else null) }
    val alarms = state.alarms.orEmpty()
    Page(stringResource(R.string.alarms), back, actions = {
        IconButton({ editing = Alarm() }, enabled = ready) { Icon(Icons.Rounded.Add, stringResource(R.string.add_alarm)) }
    }) {
        if (alarms.isEmpty()) Card {
            CardTitle(Icons.Rounded.Alarm, stringResource(R.string.no_alarms))
            Note(stringResource(R.string.no_alarms_note))
            Button({ editing = Alarm() }, enabled = ready) { Text(stringResource(R.string.add_alarm)) }
        } else Card {
            for (alarm in alarms) {
                val time = clock(LocalTime.of(alarm.hour, alarm.minute))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f).clickable(ready, stringResource(R.string.edit_alarm), Role.Button) { editing = alarm }.padding(vertical = 4.dp)) {
                        Text(time, style = MaterialTheme.typography.headlineSmall, color = if (alarm.on) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant)
                        Note(listOf(alarm.label, days(alarm.days)).filter { it.isNotEmpty() }.joinToString(", "))
                    }
                    Switch(alarm.on, { watch.editAlarm(alarm.copy(on = it)) }, Modifier.semantics { contentDescription = time }, enabled = ready)
                }
            }
        }
        Note(stringResource(R.string.alarms_note))
    }
    editing?.let { alarm ->
        AlarmDialog(alarm, isNew = alarm !in alarms, close = { editing = null }, delete = { watch.deleteAlarm(alarm) }) {
            if (alarm in alarms) watch.editAlarm(it) else watch.addAlarm(it)
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
private fun AlarmDialog(alarm: Alarm, isNew: Boolean, close: () -> Unit, delete: () -> Unit, save: (Alarm) -> Unit) {
    val time = rememberTimePickerState(alarm.hour, alarm.minute, DateFormat.is24HourFormat(LocalContext.current))
    var chosen by remember { mutableIntStateOf(alarm.days) }
    AlertDialog(
        onDismissRequest = close,
        title = { Text(stringResource(if (isNew) R.string.add_alarm else R.string.edit_alarm)) },
        text = {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                TimeInput(time)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(4.dp, Alignment.CenterHorizontally)) {
                    for (day in weekdays()) FilterChip(chosen and day.bit() != 0, { chosen = chosen xor day.bit() }, { Text(day.getDisplayName(TextStyle.SHORT, locale)) })
                }
                Note(days(chosen))
            }
        },
        confirmButton = { TextButton({ close(); save(alarm.copy(hour = time.hour, minute = time.minute, days = chosen, on = true)) }) { Text(stringResource(R.string.save)) } },
        dismissButton = {
            if (!isNew) TextButton({ close(); delete() }) { Text(stringResource(R.string.delete)) }
            TextButton(close) { Text(stringResource(R.string.cancel)) }
        },
    )
}

@Composable
fun RemindersScreen(watch: Watch, state: WatchState, ready: Boolean, back: () -> Unit) = Page(stringResource(R.string.reminders), back) {
    state.move?.let { move ->
        Card {
            SwitchRow(stringResource(R.string.move_reminder), stringResource(R.string.move_reminder_note), move.on, ready) { watch.setMove(move.copy(on = it)) }
            if (move.on) {
                Every(move.minutes, ready) { watch.setMove(move.copy(minutes = it)) }
                WindowRow(move.window, ready) { watch.setMove(move.copy(window = it)) }
            }
        }
    }
    state.water?.let { water ->
        Card {
            SwitchRow(stringResource(R.string.water_reminder), stringResource(R.string.water_reminder_note), water.on, ready) { watch.setWater(water.copy(on = it)) }
            if (water.on) {
                Every(water.minutes, ready) { watch.setWater(water.copy(minutes = it)) }
                WindowRow(water.window, ready) { watch.setWater(water.copy(window = it)) }
            }
        }
    }
    state.heartAlert?.let { alert ->
        Card {
            SwitchRow(stringResource(R.string.heart_alert), stringResource(R.string.heart_alert_note), alert.on, ready) { watch.setHeartAlert(alert.copy(on = it)) }
            if (alert.on) {
                Limit(R.string.alert_above, alert.high, 100..220, ready) { watch.setHeartAlert(alert.copy(high = it)) }
                Limit(R.string.alert_below, alert.low, 35..90, ready) { watch.setHeartAlert(alert.copy(low = it)) }
            }
        }
    }
    state.quiet?.let { quiet ->
        Card {
            // The schedule only counts while the watch's own switch is off.
            SwitchRow(stringResource(R.string.quiet_time), stringResource(R.string.quiet_time_note), quiet.scheduled, ready) { watch.setQuiet(quiet.copy(scheduled = it, now = quiet.now && !it)) }
            if (quiet.scheduled) WindowRow(quiet.window, ready) { watch.setQuiet(quiet.copy(window = it)) }
        }
    }
    if (state.move == null && state.water == null && state.heartAlert == null && state.quiet == null) Note(stringResource(R.string.reminders_waiting))
}

@Composable
private fun Every(minutes: Int, enabled: Boolean, onChange: (Int) -> Unit) {
    Text(stringResource(R.string.every_minutes), style = MaterialTheme.typography.bodyLarge)
    Choice(listOf(30, 60, 90, 120).map { it to it.toString() }, minutes, enabled, onChange)
}

@Composable
private fun Limit(title: Int, value: Int, range: IntRange, enabled: Boolean, onChange: (Int) -> Unit) {
    var edited by remember(value) { mutableIntStateOf(value) }
    val name = stringResource(title)
    Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
        Text(name, style = MaterialTheme.typography.bodyLarge)
        Note(stringResource(R.string.bpm, edited))
    }
    Slider(
        edited.toFloat(), { edited = (it / 5).toInt() * 5 }, Modifier.semantics { contentDescription = name }, enabled,
        range.first.toFloat()..range.last.toFloat(), onValueChangeFinished = { onChange(edited) },
    )
}

@Composable
private fun WindowRow(window: TimeWindow, enabled: Boolean, onChange: (TimeWindow) -> Unit) = Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
    TimeButton(R.string.from_time, window.from, enabled) { onChange(window.copy(from = it)) }
    TimeButton(R.string.to_time, window.to, enabled) { onChange(window.copy(to = it)) }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun TimeButton(label: Int, time: LocalTime, enabled: Boolean, onChange: (LocalTime) -> Unit) {
    var open by remember { mutableStateOf(false) }
    OutlinedButton({ open = true }, enabled = enabled) { Text(stringResource(label, clock(time))) }
    if (open) {
        val picked = rememberTimePickerState(time.hour, time.minute, DateFormat.is24HourFormat(LocalContext.current))
        AlertDialog(
            onDismissRequest = { open = false },
            text = { TimeInput(picked) },
            confirmButton = { TextButton({ open = false; onChange(LocalTime.of(picked.hour, picked.minute)) }) { Text(stringResource(R.string.save)) } },
            dismissButton = { TextButton({ open = false }) { Text(stringResource(R.string.cancel)) } },
        )
    }
}
