package io.github.matguitarist.apexwatch.ui

import android.graphics.BitmapFactory
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import io.github.matguitarist.apexwatch.R
import io.github.matguitarist.apexwatch.ble.LinkState
import io.github.matguitarist.apexwatch.core.*
import io.github.matguitarist.apexwatch.watch.Watch
import io.github.matguitarist.apexwatch.watch.WatchState
import java.time.LocalTime
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
fun WatchScreen(watch: Watch, link: LinkState, state: WatchState, goals: DailyGoals?, onConnect: () -> Unit, openAlarms: () -> Unit, openReminders: () -> Unit, onForget: () -> Unit) {
    val ready = link == LinkState.Ready
    Page(stringResource(R.string.watch)) {
        if (!ready) ConnectCard(link, onConnect)
        else Card {
            CardTitle(Icons.Rounded.Watch, "Apex Fit PLUS")
            state.battery?.let {
                BigValue(stringResource(R.string.percent, it.level))
                Note(stringResource(if (it.charging) R.string.charging else R.string.battery))
            }
            OutlinedButton({ watch.find(!state.finding) }) { Text(stringResource(if (state.finding) R.string.stop_ringing else R.string.find_watch)) }
        }
        if (ready) Card {
            state.alarms?.let { alarms ->
                val on = alarms.filter { it.on }.map { clock(LocalTime.of(it.hour, it.minute)) }
                OpenRow(stringResource(R.string.alarms), if (on.isEmpty()) stringResource(R.string.alarms_none_on) else on.joinToString(", "), openAlarms)
            }
            OpenRow(stringResource(R.string.reminders), stringResource(R.string.reminders_note), openReminders)
        }
        SectionTitle(stringResource(R.string.monitoring))
        Card {
            val m = state.monitoring ?: Monitoring()
            Text(stringResource(R.string.heart_rate_every), style = MaterialTheme.typography.bodyLarge)
            Choice(listOf(0 to stringResource(R.string.off)) + listOf(5, 10, 30, 60).map { it to it.toString() }, state.monitoring?.heartRateMinutes, ready) {
                watch.setMonitoring(m.copy(heartRateMinutes = it))
            }
            SwitchRow(stringResource(R.string.stress_day), checked = m.stress, enabled = ready) { watch.setMonitoring(m.copy(stress = it)) }
            SwitchRow(stringResource(R.string.oxygen_night), checked = m.sleepOxygen, enabled = ready) { watch.setMonitoring(m.copy(sleepOxygen = it)) }
            Note(stringResource(R.string.monitoring_note))
        }
        SectionTitle(stringResource(R.string.goals))
        Goals(goals ?: DailyGoals(), ready, watch::setGoals)
        SectionTitle(stringResource(R.string.screen_vibration))
        Card {
            var level by remember(state.brightness) { mutableFloatStateOf((state.brightness ?: 60).toFloat()) }
            Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
                Text(stringResource(R.string.brightness), style = MaterialTheme.typography.bodyLarge)
                Note(stringResource(R.string.percent, level.roundToInt()))
            }
            Slider(level, { level = it }, enabled = ready, valueRange = 10f..100f, onValueChangeFinished = { watch.setBrightness(level.roundToInt()) })
            state.screenSeconds?.let { seconds ->
                Text(stringResource(R.string.screen_timeout), style = MaterialTheme.typography.bodyLarge)
                Choice((listOf(5, 10, 15, 20, 30) + seconds).distinct().sorted().map { it to it.toString() }, seconds, ready, watch::setScreenSeconds)
            }
            state.raiseToWake?.let { SwitchRow(stringResource(R.string.raise_to_wake), stringResource(R.string.raise_to_wake_note), it, ready, watch::setRaiseToWake) }
            Text(stringResource(R.string.vibration), style = MaterialTheme.typography.bodyLarge)
            val names = listOf(Vibration.Off to R.string.off, Vibration.Light to R.string.vibration_light, Vibration.Medium to R.string.vibration_medium, Vibration.Strong to R.string.vibration_strong)
            Choice(names.map { (v, name) -> v to stringResource(name) }, state.vibration, ready, watch::setVibration)
        }
        SectionTitle(stringResource(R.string.faces))
        Faces(watch, state, ready)
        state.info?.let { info ->
            SectionTitle(stringResource(R.string.about_watch))
            Card {
                for ((name, value) in listOf(R.string.model to info.model, R.string.firmware to info.firmware, R.string.serial to info.serial))
                    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(16.dp)) { Note(stringResource(name), Modifier.weight(1f)); Text(value, style = MaterialTheme.typography.bodyMedium) }
                TextButton(onForget) { Text(stringResource(R.string.forget_watch)) }
            }
        }
    }
}

@Composable
private fun Goals(goals: DailyGoals, enabled: Boolean, onChange: (DailyGoals) -> Unit) = Card {
    var edited by remember(goals) { mutableStateOf(goals) }
    GoalRow(R.string.steps, HealthMetric.Steps.text(edited.steps.toDouble()), enabled) { edited = edited.copy(steps = (edited.steps + it * 500).coerceIn(500, 50_000)) }
    GoalRow(R.string.energy, HealthMetric.Energy.text(edited.calories / 1000.0), enabled) { edited = edited.copy(calories = (edited.calories + it * 50_000).coerceIn(50_000, 5_000_000)) }
    GoalRow(R.string.distance, HealthMetric.Distance.text(edited.distanceMeters / 1000.0), enabled) { edited = edited.copy(distanceMeters = (edited.distanceMeters + it * 500).coerceIn(500, 50_000)) }
    GoalRow(R.string.active_time, duration(edited.sportSeconds.toDouble()), enabled) { edited = edited.copy(sportSeconds = (edited.sportSeconds + it * 300).coerceIn(300, 6 * 3600)) }
    GoalRow(R.string.sleep, duration(edited.sleepSeconds.toDouble()), enabled) { edited = edited.copy(sleepSeconds = (edited.sleepSeconds + it * 1800).coerceIn(4 * 3600, 12 * 3600)) }
    if (edited != goals) Button({ onChange(edited) }, enabled = enabled) { Text(stringResource(R.string.save_goals)) }
}

@Composable
private fun GoalRow(name: Int, value: String, enabled: Boolean, step: (Int) -> Unit) = Row(verticalAlignment = Alignment.CenterVertically) {
    val title = stringResource(name)
    Column(Modifier.weight(1f)) {
        Text(title, style = MaterialTheme.typography.bodyLarge)
        Note(value)
    }
    IconButton({ step(-1) }, enabled = enabled) { Icon(Icons.Rounded.Remove, stringResource(R.string.lower_goal, title)) }
    IconButton({ step(1) }, enabled = enabled) { Icon(Icons.Rounded.Add, stringResource(R.string.raise_goal, title)) }
}

/** The Mac app's built-in faces, packed by tools/gen-android-dials.sh, and any .bin file. */
@Composable
private fun Faces(watch: Watch, state: WatchState, ready: Boolean) = Card {
    val context = LocalContext.current
    // One set per language: the days on a face are drawn in. The index keeps the Mac gallery's order.
    val folder = if (locale.language == "fr") "dials/fr" else "dials/en"
    val names = remember {
        runCatching { context.assets.open("dials/index.txt").bufferedReader().readLines() }.getOrDefault(emptyList())
            .map { it.split("\t") }.filter { it.size == 2 }.groupBy({ it[0] }, { it[1] })
    }
    var chosen by remember { mutableStateOf<String?>(null) }
    val file = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri: Uri? ->
        // A watchface is at most 512 KB, so anything larger is refused without reading it all.
        val bytes = uri?.let { runCatching { context.contentResolver.openInputStream(it)?.use { s -> s.readNBytes(DialUpload.MAX_BYTES + 1) } }.getOrNull() }
        if (bytes != null) watch.push(bytes)
    }
    for ((kind, title) in listOf("digital" to R.string.faces_digital, "analog" to R.string.faces_analog)) {
        Text(stringResource(title), style = MaterialTheme.typography.titleSmall)
        LazyRow(horizontalArrangement = Arrangement.spacedBy(12.dp)) { items(names[kind].orEmpty(), key = { it }) { name ->
            val image by produceState<androidx.compose.ui.graphics.ImageBitmap?>(null, name, folder) {
                value = withContext(Dispatchers.IO) { context.assets.open("$folder/$name.png").use(BitmapFactory::decodeStream)?.asImageBitmap() }
            }
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Surface({ chosen = name }, Modifier.size(96.dp, 112.dp), enabled = ready && state.uploading == null, shape = RoundedCornerShape(20.dp), color = MaterialTheme.colorScheme.surfaceContainerHighest) {
                    image?.let { Image(it, name, Modifier.fillMaxSize().clip(RoundedCornerShape(20.dp))) }
                }
                Text(name, Modifier.widthIn(max = 104.dp).padding(top = 4.dp), maxLines = 1, style = MaterialTheme.typography.labelMedium)
            }
        } }
    }
    if (state.uploading != null) {
        Note(stringResource(R.string.sending_face, (state.uploading * 100).roundToInt()))
        LinearProgressIndicator({ state.uploading }, Modifier.fillMaxWidth())
    } else {
        OutlinedButton({ file.launch(arrayOf("application/octet-stream")) }, enabled = ready) { Text(stringResource(R.string.choose_face)) }
    }
    chosen?.let { name ->
        AlertDialog(
            onDismissRequest = { chosen = null },
            title = { Text(stringResource(R.string.send_face_title, name)) },
            text = { Text(stringResource(R.string.send_face_note)) },
            confirmButton = {
                TextButton({
                    chosen = null
                    watch.push(context.assets.open("$folder/$name.bin").use { it.readBytes() })
                }) { Text(stringResource(R.string.send_face)) }
            },
            dismissButton = { TextButton({ chosen = null }) { Text(stringResource(R.string.cancel)) } },
        )
    }
}
