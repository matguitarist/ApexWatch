package io.github.matguitarist.apexwatch.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.background
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import io.github.matguitarist.apexwatch.core.*
import java.time.temporal.ChronoUnit
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.log10
import kotlin.math.pow

/** Bars for totals; a low-to-high capsule with the average as a dot for readings. Tap one to read it. */
@Composable
fun MetricChart(
    metric: HealthMetric, range: HealthRange, span: DaySpan, buckets: List<HealthBucket>, goal: Double?,
    selected: Int?, onSelect: (Int?) -> Unit, description: String, modifier: Modifier = Modifier,
) {
    val slots = when (range) { HealthRange.Day -> 24; HealthRange.Week -> 7; HealthRange.Month -> 30; HealthRange.Year -> 12 }
    fun slot(b: HealthBucket) = when (range) {
        HealthRange.Day -> b.start.hour
        HealthRange.Year -> ChronoUnit.MONTHS.between(span.first, b.start.toLocalDate()).toInt()
        else -> ChronoUnit.DAYS.between(span.first, b.start.toLocalDate()).toInt()
    }
    val highest = maxOf(buckets.maxOfOrNull { metric.plotted(it.high) } ?: 1.0, goal?.let(metric::plotted) ?: 0.0)
    val lowest = if (metric.isTotal) 0.0 else buckets.minOfOrNull { metric.plotted(it.low) } ?: 0.0
    val step = niceStep((highest - lowest).coerceAtLeast(4.0) / 4)
    val bottom = floor(lowest / step) * step
    val top = (ceil(highest / step) * step).coerceAtLeast(bottom + step).let { if (metric == HealthMetric.Oxygen) minOf(it, 100.0) else it }
    val ticks = generateSequence(bottom) { it + step }.takeWhile { it <= top + step / 100 }.toList()
    val tickLabels = ticks.map { number(it, if (step < 1) 1 else 0) }
    val xLabels = when (range) {
        HealthRange.Day -> listOf(0, 6, 12, 18).map { it to date(span.first.atTime(it, 0), "H") }
        HealthRange.Week -> (0..6).map { it to date(span.first.plusDays(it.toLong()), "EEE") }
        HealthRange.Month -> listOf(1, 8, 15, 22, 29).map { it to date(span.first.plusDays(it.toLong()), "dMMM") }
        HealthRange.Year -> (1..11 step 2).map { it to date(span.first.plusMonths(it.toLong()), "MMM") }
    }
    val colors = MaterialTheme.colorScheme
    val style = MaterialTheme.typography.labelSmall.copy(color = colors.onSurfaceVariant)
    val measurer = rememberTextMeasurer()
    val current by rememberUpdatedState(onSelect)

    Canvas(
        modifier.fillMaxWidth().height(220.dp).semantics { contentDescription = description }.pointerInput(range, buckets) {
            detectTapGestures { at ->
                val index = (at.x / ((size.width - AXIS.toPx()) / slots)).toInt()
                current(index.takeIf { i -> buckets.any { slot(it) == i } && i != selected })
            }
        },
    ) {
        val plot = Size(size.width - AXIS.toPx(), size.height - 24.dp.toPx())
        val head = 8.dp.toPx()
        fun y(v: Double) = head + ((1 - (v - bottom) / (top - bottom)) * (plot.height - head)).toFloat()
        ticks.forEachIndexed { i, tick ->
            drawLine(colors.outlineVariant, Offset(0f, y(tick)), Offset(plot.width, y(tick)), 1.dp.toPx())
            val label = measurer.measure(tickLabels[i], style)
            drawText(label, topLeft = Offset(plot.width + 6.dp.toPx(), y(tick) - label.size.height / 2f))
        }
        val slotWidth = plot.width / slots
        val barWidth = (slotWidth * 0.62f).coerceAtMost(28.dp.toPx())
        val corner = CornerRadius(minOf(4.dp.toPx(), barWidth / 2))
        for (b in buckets) {
            val index = slot(b)
            val center = slotWidth * (index + 0.5f)
            val color = if (selected == null || selected == index) colors.primary else colors.primary.copy(alpha = 0.35f)
            if (metric.isTotal) {
                val from = y(metric.plotted(b.value))
                val bar = Path().apply {
                    addRoundRect(androidx.compose.ui.geometry.RoundRect(center - barWidth / 2, from, center + barWidth / 2, plot.height, corner, corner, CornerRadius.Zero, CornerRadius.Zero))
                }
                drawPath(bar, color)
            } else {
                val radius = minOf(barWidth, 8.dp.toPx()) / 2
                val from = y(metric.plotted(b.high)) - radius
                val height = y(metric.plotted(b.low)) + radius - from
                drawRoundRect(color.copy(alpha = color.alpha * 0.4f), Offset(center - radius, from), Size(radius * 2, height), CornerRadius(radius))
                drawCircle(color, radius, Offset(center, y(metric.plotted(b.value))))
            }
        }
        if (goal != null) {
            val at = y(metric.plotted(goal))
            drawLine(colors.onSurfaceVariant, Offset(0f, at), Offset(plot.width, at), 1.5.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(4.dp.toPx(), 4.dp.toPx())))
        }
        for ((index, text) in xLabels) {
            val label = measurer.measure(text, style, softWrap = false)
            val x = (slotWidth * (index + 0.5f) - label.size.width / 2f).coerceIn(0f, plot.width - label.size.width)
            drawText(label, topLeft = Offset(x, plot.height + 6.dp.toPx()))
        }
    }
}

private val AXIS = 44.dp

/** 1, 2 or 5 times a power of ten, at least as large as asked. */
fun niceStep(raw: Double): Double {
    val power = 10.0.pow(floor(log10(raw)))
    return listOf(1.0, 2.0, 5.0, 10.0).first { it * power >= raw * 0.999 } * power
}

/** Three rings: steps outside, then energy, then active time. */
@Composable
fun GoalRings(fractions: List<Float>, description: String, modifier: Modifier = Modifier) {
    val color = MaterialTheme.colorScheme.primary
    val track = MaterialTheme.colorScheme.surfaceContainerHighest
    Canvas(modifier.semantics { contentDescription = description }) {
        val width = size.minDimension * 0.095f
        fractions.forEachIndexed { i, fraction ->
            val inset = width / 2 + i * width * 1.35f
            val box = Size(size.width - inset * 2, size.height - inset * 2)
            val shade = color.copy(alpha = 1f - i * 0.28f)
            drawArc(track, 0f, 360f, false, Offset(inset, inset), box, style = Stroke(width))
            drawArc(shade, -90f, 360f * fraction.coerceIn(0f, 1f), false, Offset(inset, inset), box, style = Stroke(width, cap = StrokeCap.Round))
        }
    }
}

/** Seven small bars, today last. */
@Composable
fun WeekBars(values: List<Double?>, modifier: Modifier = Modifier) {
    val color = MaterialTheme.colorScheme.primary
    Canvas(modifier.size(72.dp, 32.dp)) {
        val most = values.filterNotNull().maxOrNull()?.takeIf { it > 0 } ?: return@Canvas
        val slot = size.width / values.size
        values.forEachIndexed { i, v ->
            val height = ((v ?: 0.0) / most * size.height).toFloat()
            if (height > 0) drawRoundRect(
                if (i == values.lastIndex) color else color.copy(alpha = 0.4f),
                Offset(i * slot, size.height - height), Size(slot * 0.66f, height), CornerRadius(2.dp.toPx()),
            )
        }
    }
}

/** The night's stages over time, one row each. */
@Composable
fun NightChart(session: SleepSession, analytics: HealthAnalytics, description: String, modifier: Modifier = Modifier) {
    val stages = SleepStage.entries
    val colors = stages.map { it.color }
    val labels = stages.map { androidx.compose.ui.res.stringResource(it.title) }
    val style = MaterialTheme.typography.labelSmall.copy(color = MaterialTheme.colorScheme.onSurfaceVariant)
    val line = MaterialTheme.colorScheme.outlineVariant
    val measurer = rememberTextMeasurer()
    val firstHour = analytics.time(session.start).truncatedTo(ChronoUnit.HOURS).plusHours(1)
    val last = analytics.time(session.end)
    val hours = generateSequence(firstHour) { it.plusHours(2) }.takeWhile { it < last }.toList().map { it to date(it, "H") }
    val start = analytics.time(session.start)
    val seconds = (session.end - session.start).toFloat()
    Canvas(modifier.fillMaxWidth().height(200.dp).semantics { contentDescription = description }) {
        val labelWidth = labels.maxOf { measurer.measure(it, style).size.width } + 12.dp.toPx()
        val plotWidth = size.width - labelWidth
        val plotHeight = size.height - 24.dp.toPx()
        val row = plotHeight / stages.size
        for ((hour, text) in hours) {
            val x = labelWidth + ChronoUnit.SECONDS.between(start, hour) / seconds * plotWidth
            drawLine(line, Offset(x, 0f), Offset(x, plotHeight), 1.dp.toPx())
            val label = measurer.measure(text, style)
            drawText(label, topLeft = Offset((x - label.size.width / 2f).coerceAtMost(size.width - label.size.width), plotHeight + 6.dp.toPx()))
        }
        stages.forEachIndexed { i, _ ->
            val label = measurer.measure(labels[i], style)
            drawText(label, topLeft = Offset(0f, row * (i + 0.5f) - label.size.height / 2f))
        }
        for (s in session.segments) {
            val i = stages.indexOf(s.stage)
            val x = labelWidth + (s.start - session.start) / seconds * plotWidth
            drawRoundRect(colors[i], Offset(x, row * i + row * 0.15f), Size((s.seconds / seconds * plotWidth).coerceAtLeast(2f), row * 0.7f), CornerRadius(3.dp.toPx()))
        }
    }
}

/** The share of each stage, as one bar with small gaps. */
@Composable
fun StageBar(shares: List<Pair<SleepStage, Float>>, modifier: Modifier = Modifier) {
    Row(modifier.fillMaxWidth().height(12.dp).clip(CircleShape), horizontalArrangement = Arrangement.spacedBy(2.dp)) {
        for ((stage, share) in shares) if (share > 0) Box(Modifier.weight(share).fillMaxHeight().background(stage.color))
    }
}

@Composable
fun ShareBar(share: Float, modifier: Modifier = Modifier) {
    Box(modifier.height(8.dp).clip(RoundedCornerShape(4.dp)).background(MaterialTheme.colorScheme.surfaceContainerHighest)) {
        Box(Modifier.fillMaxWidth(share.coerceIn(0f, 1f)).fillMaxHeight().clip(RoundedCornerShape(4.dp)).background(MaterialTheme.colorScheme.primary))
    }
}
