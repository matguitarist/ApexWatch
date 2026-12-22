package io.github.matguitarist.apexwatch.ui

import android.Manifest
import android.app.LocaleManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.LocaleList
import android.provider.Settings as SystemSettings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import io.github.matguitarist.apexwatch.*
import io.github.matguitarist.apexwatch.R
import io.github.matguitarist.apexwatch.health.HealthConnect
import io.github.matguitarist.apexwatch.watch.NotificationForwarder
import io.github.matguitarist.apexwatch.watch.WeatherSource
import java.time.LocalDate
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private const val VENDOR_APP = "com.dongxin.watch_app"

@Composable
fun SettingsScreen(settings: Settings, prefs: Preferences, openApps: () -> Unit) {
    val context = LocalContext.current
    var access by remember { mutableStateOf(false) }
    var vendor by remember { mutableStateOf(false) }
    var health by remember { mutableStateOf(false) }
    // Read again on every return, since people change these in the system's settings.
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) {
        access = context.getSystemService(NotificationManager::class.java).isNotificationListenerAccessGranted(NotificationForwarder.component(context))
        vendor = runCatching { context.packageManager.getPackageInfo(VENDOR_APP, 0) }.isSuccess
        health = HealthConnect.allowed(context)
    }
    val answerCalls = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {}
    val location = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        settings.change { it.copy(weather = granted) }
        if (granted) WeatherSource.updatePlace(context, settings) { context.watch.refreshWeather() }
    }
    val healthAccess = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
        health = HealthConnect.allowed(context)
        settings.change { it.copy(healthConnect = health) }
        if (health) context.watch.syncNow()
    }

    Page(stringResource(R.string.settings)) {
        if (vendor) Card {
            Text(stringResource(R.string.vendor_title), style = MaterialTheme.typography.titleSmall)
            Note(stringResource(R.string.vendor_note))
            OutlinedButton({
                context.startActivity(Intent(SystemSettings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", VENDOR_APP, null)))
            }) { Text(stringResource(R.string.vendor_open)) }
        }
        SectionTitle(stringResource(R.string.on_your_wrist))
        Card {
            if (!access) {
                Text(stringResource(R.string.notification_access), style = MaterialTheme.typography.bodyLarge)
                Note(stringResource(R.string.notification_access_note))
                Button({
                    context.startActivity(Intent(SystemSettings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS)
                        .putExtra(SystemSettings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME, NotificationForwarder.component(context).flattenToString()))
                }) { Text(stringResource(R.string.allow)) }
            } else {
                SwitchRow(stringResource(R.string.notifications), stringResource(R.string.notifications_note), prefs.notifications) { on -> settings.change { it.copy(notifications = on) } }
                if (prefs.notifications && prefs.seenApps.isNotEmpty()) TextButton(openApps) { Text(stringResource(R.string.choose_apps)) }
                SwitchRow(stringResource(R.string.calls), stringResource(R.string.calls_note), prefs.calls) { on ->
                    settings.change { it.copy(calls = on) }
                    if (on) answerCalls.launch(Manifest.permission.ANSWER_PHONE_CALLS)
                }
            }
            SwitchRow(stringResource(R.string.weather), stringResource(R.string.weather_note), prefs.weather) { on ->
                if (on) location.launch(Manifest.permission.ACCESS_COARSE_LOCATION)
                else settings.change { it.copy(weather = false, latitude = null, longitude = null, place = "") }
            }
        }
        SectionTitle(stringResource(R.string.health_data))
        Card {
            SwitchRow(stringResource(R.string.health_connect), stringResource(R.string.health_connect_note), prefs.healthConnect && health) { on ->
                if (on) healthAccess.launch(HealthConnect.permissions.toTypedArray()) else settings.change { it.copy(healthConnect = false) }
            }
            Files()
            Note(stringResource(R.string.files_note))
        }
        SectionTitle(stringResource(R.string.language))
        Card {
            val locales = context.getSystemService(LocaleManager::class.java)
            val chosen = locales.applicationLocales.takeIf { !it.isEmpty }?.get(0)?.language ?: ""
            Choice(listOf("" to stringResource(R.string.language_system), "en" to "English", "fr" to "Français"), chosen) { locales.applicationLocales = LocaleList.forLanguageTags(it) }
        }
        Note(stringResource(R.string.version, BuildConfig.VERSION_NAME))
        Note(stringResource(R.string.privacy))
    }
}

@Composable
private fun Files() {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val export = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) { uri ->
        if (uri != null) scope.launch(Dispatchers.IO) {
            val done = runCatching { context.contentResolver.openOutputStream(uri, "wt")!!.use { it.write(context.watch.exportJson()!!.toByteArray()) } }.isSuccess
            context.watch.messages.emit(if (done) R.string.export_done else R.string.export_failed)
        }
    }
    val import = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) scope.launch {
            val text = withContext(Dispatchers.IO) { runCatching { context.contentResolver.openInputStream(uri)!!.use { it.readBytes().decodeToString() } }.getOrDefault("") }
            context.watch.import(text)
        }
    }
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        OutlinedButton({ export.launch("ApexWatch ${LocalDate.now()}.json") }) { Text(stringResource(R.string.export)) }
        OutlinedButton({ import.launch(arrayOf("application/json", "application/octet-stream")) }) { Text(stringResource(R.string.import_file)) }
    }
}

/** Every app that has posted a notification, each with a switch. */
@Composable
fun AppsScreen(settings: Settings, prefs: Preferences, back: () -> Unit) = Page(stringResource(R.string.choose_apps), back) {
    val context: Context = LocalContext.current
    val apps = remember(prefs.seenApps) { prefs.seenApps.map { it to NotificationForwarder.appName(context, it) }.sortedBy { it.second.lowercase() } }
    Card {
        for ((app, name) in apps) SwitchRow(name, checked = app !in prefs.mutedApps) { on ->
            settings.change { it.copy(mutedApps = if (on) it.mutedApps - app else it.mutedApps + app) }
        }
    }
    Note(stringResource(R.string.apps_note))
}
