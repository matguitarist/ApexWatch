package io.github.matguitarist.apexwatch

import android.Manifest
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.testTagsAsResourceId
import androidx.compose.ui.text.style.TextOverflow
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import io.github.matguitarist.apexwatch.ble.LinkState
import io.github.matguitarist.apexwatch.core.*
import io.github.matguitarist.apexwatch.ui.*
import io.github.matguitarist.apexwatch.watch.WatchService
import io.github.matguitarist.apexwatch.watch.WeatherSource

private enum class Tab { Summary, Workouts, Watch, Settings }
private enum class Sub { Apps, Alarms, Reminders }

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        // Screenshots of a debug copy: sample data, one page, over the lock screen (tools/snap-android.sh).
        val page = if (BuildConfig.DEBUG) intent.getStringExtra("page") else null
        if (page != null) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
            // "live" uses the real watch instead: tools/live-android.sh.
            if (page == "live") WatchService.start(this) else Seed.show(watch)
            if (intent.hasExtra("alert")) watch.testAlert()
        } else if (settings.now.address != null) {
            WatchService.start(this)
        }
        setContent { ApexTheme { if (page == "widget") WidgetPreview() else App(page) } }
    }

    override fun onStart() {
        super.onStart()
        if (settings.now.weather) WeatherSource.updatePlace(this, settings) { watch.refreshWeather() }
    }
}

@OptIn(ExperimentalComposeUiApi::class)
@Composable
private fun App(page: String?) {
    val context = LocalContext.current
    val watch = context.watch
    val settings = context.settings
    val prefs by settings.values.collectAsStateWithLifecycle()
    val realLink by watch.link.state.collectAsStateWithLifecycle()
    val link = if (page != null && page != "connect" && page != "live") LinkState.Ready else realLink
    val state by watch.state.collectAsStateWithLifecycle()
    val health by watch.health.collectAsStateWithLifecycle()

    var tab by rememberSaveable { mutableStateOf(Tab.entries.firstOrNull { it.name.equals(page, true) } ?: Tab.Summary) }
    var metric by rememberSaveable { mutableStateOf(HealthMetric.entries.firstOrNull { page?.startsWith(it.name, true) == true }) }
    var sub by rememberSaveable { mutableStateOf(Sub.entries.firstOrNull { page?.startsWith(it.name, true) == true }) }
    val snackbar = remember { SnackbarHostState() }
    LaunchedEffect(Unit) { watch.messages.collect { snackbar.showSnackbar(context.getString(it)) } }

    val permissions = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
        // The service holds the connection, so it starts with the first search.
        if (watch.link.allowed()) { WatchService.start(context); watch.connect() }
    }
    fun connect() = permissions.launch(arrayOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT, Manifest.permission.POST_NOTIFICATIONS))

    Scaffold(
        Modifier.semantics { testTagsAsResourceId = true },
        snackbarHost = { SnackbarHost(snackbar) },
        bottomBar = {
            NavigationBar(containerColor = MaterialTheme.colorScheme.surfaceContainer) {
                for (t in Tab.entries) {
                    val (icon, title) = when (t) {
                        Tab.Summary -> Icons.Rounded.Favorite to R.string.summary
                        Tab.Workouts -> Icons.Rounded.FitnessCenter to R.string.workouts
                        Tab.Watch -> Icons.Rounded.Watch to R.string.watch
                        Tab.Settings -> Icons.Rounded.Settings to R.string.settings
                    }
                    NavigationBarItem(tab == t, { tab = t; metric = null; sub = null }, { Icon(icon, null) }, label = { Text(stringResource(title), maxLines = 1, softWrap = false, overflow = TextOverflow.Visible, style = MaterialTheme.typography.labelSmall) })
                }
            }
        },
        contentWindowInsets = WindowInsets(0),
    ) { inner ->
        Box(Modifier.padding(inner).consumeWindowInsets(inner).windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal))) {
            val shown = metric
            val data = health
            when {
                shown != null && data != null -> {
                    BackHandler { metric = null }
                    MetricScreen(shown, data, state.checking, link == LinkState.Ready && state.syncing == null, watch::check, { metric = null },
                        if (page?.endsWith("-day") == true) HealthRange.Day else HealthRange.Week)
                }
                sub != null -> {
                    val back = { sub = null }
                    BackHandler(onBack = back)
                    when (sub) {
                        Sub.Alarms -> AlarmsScreen(watch, state, link == LinkState.Ready, back, startNew = page == "alarms-new")
                        Sub.Reminders -> RemindersScreen(watch, state, link == LinkState.Ready, back)
                        else -> AppsScreen(settings, prefs, back)
                    }
                }
                else -> {
                    BackHandler(tab != Tab.Summary) { tab = Tab.Summary }
                    when (tab) {
                        Tab.Summary -> SummaryScreen(data, link, state, if (page != null && page != "live") System.currentTimeMillis() - 240_000 else prefs.lastSync, ::connect, watch::syncNow, { watch.setMonitoring(Monitoring.recommended) }, { metric = it }, { tab = Tab.Workouts })
                        Tab.Workouts -> WorkoutsScreen(data)
                        Tab.Watch -> WatchScreen(watch, link, state, data?.database?.goals, ::connect, { sub = Sub.Alarms }, { sub = Sub.Reminders }) { watch.forget(); WatchService.stop(context) }
                        Tab.Settings -> SettingsScreen(settings, prefs) { sub = Sub.Apps }
                    }
                }
            }
        }
    }
}
