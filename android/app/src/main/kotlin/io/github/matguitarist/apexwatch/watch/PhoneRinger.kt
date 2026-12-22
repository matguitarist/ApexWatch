package io.github.matguitarist.apexwatch.watch

import android.app.*
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.*
import io.github.matguitarist.apexwatch.R

/** Rings the phone, even on silent, when the watch looks for it. Stops by itself after a minute. */
class PhoneRinger(private val context: Context) {
    private var player: MediaPlayer? = null
    private val handler = Handler(Looper.getMainLooper())
    private val notifications = context.getSystemService(NotificationManager::class.java)
    private val vibrator = context.getSystemService(VibratorManager::class.java).defaultVibrator

    fun start() = handler.post {
        if (player != null) return@post
        val sound = RingtoneManager.getActualDefaultRingtoneUri(context, RingtoneManager.TYPE_RINGTONE)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
        val alarm = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build()
        player = runCatching {
            MediaPlayer().apply {
                setAudioAttributes(alarm)
                setDataSource(context, sound)
                isLooping = true
                prepare()
                start()
            }
        }.getOrNull()
        vibrator.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 600, 400), 0), VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM))
        notifications.createNotificationChannel(NotificationChannel(CHANNEL, context.getString(R.string.channel_find), NotificationManager.IMPORTANCE_HIGH).apply { setSound(null, null) })
        val stop = PendingIntent.getService(context, 0, Intent(context, WatchService::class.java).setAction(WatchService.STOP_RINGING), PendingIntent.FLAG_IMMUTABLE)
        notifications.notify(ID, Notification.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_watch)
            .setContentTitle(context.getString(R.string.find_phone_title))
            .setContentIntent(stop).setDeleteIntent(stop)
            .addAction(Notification.Action.Builder(null, context.getString(R.string.find_phone_stop), stop).build())
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .build())
        handler.postDelayed(::stop, 60_000)
    }

    fun stop() {
        handler.removeCallbacksAndMessages(null)
        player?.release()
        player = null
        vibrator.cancel()
        notifications.cancel(ID)
    }

    private companion object { const val CHANNEL = "find"; const val ID = 2 }
}
