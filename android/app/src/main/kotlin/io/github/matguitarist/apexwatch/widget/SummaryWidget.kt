package io.github.matguitarist.apexwatch.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.icu.text.NumberFormat
import android.view.View
import android.widget.RemoteViews
import io.github.matguitarist.apexwatch.*
import io.github.matguitarist.apexwatch.R
import io.github.matguitarist.apexwatch.core.*
import java.time.LocalDate
import kotlin.math.roundToInt
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.*

/** Steps against the goal, the last heart rate and last night's sleep, on the home screen. */
class SummaryWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        // After a restart the records are still being read.
        val pending = goAsync()
        CoroutineScope(Dispatchers.Default).launch {
            try {
                val health = withTimeoutOrNull(8000) { context.watch.health.filterNotNull().first() } ?: return@launch
                manager.updateAppWidget(ids, views(context, health))
            } finally {
                pending.finish()
            }
        }
    }

    companion object {
        /** Redraws the widgets as records come in. Call once per process. */
        @OptIn(FlowPreview::class)
        fun follow(context: Context, scope: CoroutineScope) {
            scope.launch {
                context.watch.health.filterNotNull().debounce(2000).collect { health ->
                    val manager = AppWidgetManager.getInstance(context)
                    val ids = manager.getAppWidgetIds(ComponentName(context, SummaryWidget::class.java))
                    if (ids.isNotEmpty()) manager.updateAppWidget(ids, views(context, health))
                }
            }
        }

        fun views(context: Context, health: HealthAnalytics): RemoteViews {
            val today = LocalDate.now()
            val steps = health.value(HealthMetric.Steps, today) ?: 0.0
            val goal = health.goal(HealthMetric.Steps)?.takeIf { it > 0 }
            val none = context.getString(R.string.widget_none)
            val sleep = health.mainSleep(today)?.let { (it.asleep / 60.0).roundToInt() }
            return RemoteViews(context.packageName, R.layout.widget_summary).apply {
                setTextViewText(R.id.steps, NumberFormat.getInstance().format(steps.toLong()))
                setViewVisibility(R.id.progress, if (goal == null) View.GONE else View.VISIBLE)
                if (goal != null) setProgressBar(R.id.progress, 100, (steps / goal * 100).toInt().coerceIn(0, 100), false)
                setTextViewText(R.id.heart, health.latest(HealthMetric.HeartRate)?.takeIf { health.day(it.t) == today }?.let { context.getString(R.string.bpm, it.v) } ?: none)
                setTextViewText(R.id.sleep, sleep?.let { context.getString(R.string.hours_minutes, it / 60, it % 60) } ?: none)
                setOnClickPendingIntent(android.R.id.background, PendingIntent.getActivity(context, 1, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE))
            }
        }
    }
}
