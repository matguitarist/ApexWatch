package io.github.matguitarist.apexwatch.watch

import android.app.*
import android.bluetooth.BluetoothAdapter
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.util.Log
import io.github.matguitarist.apexwatch.*
import io.github.matguitarist.apexwatch.R
import io.github.matguitarist.apexwatch.ble.LinkState
import io.github.matguitarist.apexwatch.core.PhoneRequest
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.combine

/** Keeps the watch connected while the app is closed, and answers what the watch asks. */
class WatchService : Service() {
    private val scope = MainScope()
    private val ringer by lazy { PhoneRinger(this) }

    private val bluetooth = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.getIntExtra(BluetoothAdapter.EXTRA_STATE, 0)) {
                BluetoothAdapter.STATE_TURNING_OFF -> watch.disconnect()
                BluetoothAdapter.STATE_ON, BluetoothAdapter.STATE_OFF -> watch.connect()
            }
        }
    }

    override fun onBind(intent: Intent?) = null

    override fun onCreate() {
        super.onCreate()
        getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(CHANNEL, getString(R.string.channel_connection), NotificationManager.IMPORTANCE_MIN),
        )
        startForeground(1, notification(getString(R.string.link_connecting)), ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE)
        registerReceiver(bluetooth, IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED))
        watch.onPhoneRequest = { request ->
            when (request) {
                PhoneRequest.FindPhone -> ringer.start()
                PhoneRequest.StopFindPhone -> ringer.stop()
                PhoneRequest.AcceptCall -> NotificationForwarder.current?.answer(true)
                PhoneRequest.RejectCall -> NotificationForwarder.current?.answer(false)
                else -> Unit
            }
        }
        watch.connect()
        scope.launch {
            combine(watch.link.state, watch.state) { link, state -> link to state.battery?.level }.collect { (link, battery) ->
                val text = if (link == LinkState.Ready && battery != null) getString(R.string.link_ready_battery, battery) else getString(link.text)
                getSystemService(NotificationManager::class.java).notify(1, notification(text))
            }
        }
        scope.launch { while (true) { delay(30_000); watch.tick() } }
        scope.launch { while (true) { delay(2 * 3600_000); watch.sendWeather() } }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == STOP_RINGING) ringer.stop()
        return START_STICKY
    }

    override fun onDestroy() {
        ringer.stop()
        scope.cancel()
        unregisterReceiver(bluetooth)
        watch.onPhoneRequest = {}
        watch.disconnect()
        super.onDestroy()
    }

    private fun notification(text: String): Notification = Notification.Builder(this, CHANNEL)
        .setSmallIcon(R.drawable.ic_watch)
        .setContentTitle(text)
        .setContentIntent(PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE))
        .setOngoing(true)
        .build()

    companion object {
        private const val CHANNEL = "connection"
        const val STOP_RINGING = "stop-ringing"

        /** Starts once a watch is known and Bluetooth is allowed. */
        fun start(context: Context) {
            if (!context.watch.link.allowed()) return
            runCatching { context.startForegroundService(Intent(context, WatchService::class.java)) }
                .onFailure { Log.w("WatchService", "not started", it) }
        }

        fun stop(context: Context) { context.stopService(Intent(context, WatchService::class.java)) }
    }
}

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (context.settings.now.address != null) WatchService.start(context)
    }
}

val LinkState.text: Int get() = when (this) {
    LinkState.Off -> R.string.link_off
    LinkState.BluetoothOff -> R.string.link_bluetooth_off
    LinkState.NoPermission -> R.string.link_no_permission
    LinkState.Searching -> R.string.link_searching
    LinkState.NotFound -> R.string.link_not_found
    LinkState.Connecting -> R.string.link_connecting
    LinkState.Ready -> R.string.link_ready
}
