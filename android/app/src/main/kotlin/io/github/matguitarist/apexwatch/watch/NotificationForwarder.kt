package io.github.matguitarist.apexwatch.watch

import android.Manifest.permission.ANSWER_PHONE_CALLS
import android.app.Notification
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.telecom.TelecomManager
import android.util.Log
import io.github.matguitarist.apexwatch.ble.LinkState
import io.github.matguitarist.apexwatch.core.WatchAlert
import io.github.matguitarist.apexwatch.settings
import io.github.matguitarist.apexwatch.watch
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

/** Shows the phone's notifications and calls on the watch. Nothing is stored, and nothing leaves the phone but to the watch. */
class NotificationForwarder : NotificationListenerService() {
    private class Shown(val alert: WatchAlert, val text: String)

    private val shown = LinkedHashMap<String, Shown>()
    private var nextId = 1
    private var call: StatusBarNotification? = null

    override fun onListenerConnected() { current = this }
    override fun onListenerDisconnected() { current = null }

    override fun onNotificationPosted(posted: StatusBarNotification, ranking: RankingMap) {
        if (posted.packageName == packageName) return
        val n = posted.notification
        if (n.category == Notification.CATEGORY_CALL) return onCall(posted)
        if (n.flags and SKIPPED != 0 || n.category in QUIET || n.extras.containsKey(Notification.EXTRA_MEDIA_SESSION)) return
        val app = posted.packageName
        if (app !in settings.now.seenApps) settings.change { it.copy(seenApps = it.seenApps + app) }
        val rank = Ranking()
        if (ranking.getRanking(posted.key, rank)) {
            // Silent on the phone, silent on the watch; Do Not Disturb counts too.
            if (rank.importance < IMPORTANCE_DEFAULT || !rank.matchesInterruptionFilter()) return
        }
        if (!settings.now.notifications || app in settings.now.mutedApps || watch.link.state.value != LinkState.Ready) return

        val title = n.extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty().ifEmpty { appName(app) }
        val body = (n.extras.getCharSequence(Notification.EXTRA_BIG_TEXT) ?: n.extras.getCharSequence(Notification.EXTRA_TEXT))?.toString().orEmpty()
        val text = "$title\n$body"
        val before = shown[posted.key]
        if (before != null && (before.text == text || n.flags and Notification.FLAG_ONLY_ALERT_ONCE != 0)) return
        val alert = WatchAlert(before?.alert?.id ?: nextId++, WatchAlert.kind(app), title, body, stamp(posted.postTime))
        shown[posted.key] = Shown(alert, text)
        if (shown.size > 50) shown.remove(shown.keys.first())
        watch.alert(alert)
    }

    override fun onNotificationRemoved(removed: StatusBarNotification) {
        if (removed.key == call?.key) endCall()
        shown.remove(removed.key)?.let { watch.clear(it.alert) }
    }

    private fun onCall(posted: StatusBarNotification) {
        val type = posted.notification.extras.getInt(Notification.EXTRA_CALL_TYPE, 0)
        // Apps without the call style show an incoming call full screen.
        val ringing = type == Notification.CallStyle.CALL_TYPE_INCOMING || type == 0 && posted.notification.fullScreenIntent != null
        if (!ringing) { if (posted.key == call?.key) endCall(); return }
        val again = posted.key == call?.key
        call = posted
        if (again || !settings.now.calls || watch.link.state.value != LinkState.Ready) return
        val caller = posted.notification.extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty().ifEmpty { appName(posted.packageName) }
        watch.alert(callAlert(caller, posted.postTime))
    }

    private fun endCall() {
        call = null
        watch.clear(callAlert("", 0))
    }

    /** The person pressed answer or decline on the watch. */
    fun answer(accept: Boolean) {
        val ringing = call ?: return
        val telecom = getSystemService(TelecomManager::class.java)
        if (ringing.packageName == telecom.defaultDialerPackage && checkSelfPermission(ANSWER_PHONE_CALLS) == PackageManager.PERMISSION_GRANTED) {
            @Suppress("DEPRECATION") // still the only way for an app that isn't the dialer
            if (accept) telecom.acceptRingingCall() else telecom.endCall()
            return
        }
        val key = if (accept) Notification.EXTRA_ANSWER_INTENT else Notification.EXTRA_DECLINE_INTENT
        val intent = ringing.notification.extras.getParcelable(key, PendingIntent::class.java) ?: return
        runCatching { intent.send() }.onFailure { Log.w("Calls", "not answered", it) }
    }

    private fun appName(app: String) = appName(this, app)

    companion object {
        /** The running listener, once the person allowed notification access. */
        @Volatile var current: NotificationForwarder? = null
            private set

        private const val IMPORTANCE_DEFAULT = 3
        private const val SKIPPED = Notification.FLAG_ONGOING_EVENT or Notification.FLAG_FOREGROUND_SERVICE or
            Notification.FLAG_GROUP_SUMMARY or Notification.FLAG_LOCAL_ONLY
        private val QUIET = setOf(Notification.CATEGORY_TRANSPORT, Notification.CATEGORY_PROGRESS, Notification.CATEGORY_SERVICE, Notification.CATEGORY_NAVIGATION)

        private val format = DateTimeFormatter.ofPattern("yyyyMMdd'T'HHmmss")
        fun stamp(millis: Long): String = Instant.ofEpochMilli(millis).atZone(ZoneId.systemDefault()).format(format)
        fun callAlert(caller: String, at: Long) = WatchAlert(9999, WatchAlert.INCOMING_CALL, caller, "", stamp(at))

        fun component(context: Context) = ComponentName(context, NotificationForwarder::class.java)

        fun appName(context: Context, app: String): String = runCatching {
            context.packageManager.let { it.getApplicationLabel(it.getApplicationInfo(app, 0)).toString() }
        }.getOrDefault(app)
    }
}
