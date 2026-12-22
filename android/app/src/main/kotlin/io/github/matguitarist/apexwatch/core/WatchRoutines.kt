package io.github.matguitarist.apexwatch.core

import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime

// Alarms, reminders and quiet time. Each keeps the fields it doesn't show, so writing one back never resets them.

/** Days as the watch counts them: bit 0 is Sunday, bit 6 Saturday. */
const val EVERY_DAY = 127

/** One alarm (message 22). With no days it rings once, on [date]. */
data class Alarm(
    val id: Int = 0, val hour: Int = 7, val minute: Int = 0, val days: Int = 0, val on: Boolean = true,
    val date: LocalDate? = null, val snooze: Boolean = true, val snoozeMinutes: Int = 10,
    val action: Int = LONG_VIBRATION, val label: String = "",
) {
    /** Ready to send: a one-time alarm that is on gets the next day its time comes. */
    fun scheduled(now: LocalDateTime): Alarm = when {
        days != 0 -> copy(date = null)
        !on && date != null -> this
        else -> copy(date = if (LocalTime.of(hour, minute) > now.toLocalTime()) now.toLocalDate() else now.toLocalDate().plusDays(1))
    }

    fun add() = frame(0)
    fun edit() = frame(1)
    fun delete() = EAFrame(22) { number(1, 2); number(2, id, true) }

    private fun frame(operation: Int) = EAFrame(22) {
        number(1, operation)
        if (operation != 0) number(2, id, true)
        message(3) {
            number(2, id); number(3, hour, true); number(4, minute, true)
            date?.let { number(5, it.year); number(6, it.monthValue); number(7, it.dayOfMonth) }
            number(8, days); number(9, if (on) 1 else 0, true)
            number(10, if (snooze) 1 else 0, true); number(11, snoozeMinutes); number(12, action)
            text(13, label, 60)
        }
    }

    companion object {
        private const val LONG_VIBRATION = 5

        /** The alarms among the watch's reminders, earliest first. */
        fun list(frame: EAFrame): List<Alarm> = Protobuf.decode(frame.payload).filter { it.number == 3 }.mapNotNull { field ->
            val f = Fields(field.bytes ?: return@mapNotNull null)
            if (f[1] != 0 || f[3] !in 0..23 || f[4] !in 0..59) return@mapNotNull null
            Alarm(
                f[2], f[3], f[4], f[8] and EVERY_DAY, f[9] != 0, runCatching { LocalDate.of(f[5], f[6], f[7]) }.getOrNull(),
                f[10] != 0, f[11], f[12], Protobuf.decode(field.bytes).firstOrNull { it.number == 13 }?.text.orEmpty(),
            )
        }.sortedWith(compareBy({ it.hour }, { it.minute }))
    }
}

/** From one time of day to another, across midnight when the end is earlier. */
data class TimeWindow(val from: LocalTime, val to: LocalTime) {
    companion object {
        fun of(fromHour: Int, fromMinute: Int, toHour: Int, toMinute: Int) = TimeWindow(
            LocalTime.of(fromHour.coerceIn(0, 23), fromMinute.coerceIn(0, 59)), LocalTime.of(toHour.coerceIn(0, 23), toMinute.coerceIn(0, 59)),
        )
    }
}

private val daytime = TimeWindow(LocalTime.of(9, 0), LocalTime.of(21, 0))

/** A nudge after sitting too long (message 18). The watch writes on as 11 and off as 10. */
data class MoveReminder(
    val on: Boolean = false, val minutes: Int = 60, val window: TimeWindow = daytime, val days: Int = EVERY_DAY, val steps: Int = 50,
    val noon: List<Int> = listOf(0, 0, 0, 0, 0),
) {
    fun frame() = EAFrame(18) {
        number(1, minutes); number(2, days)
        number(3, window.from.hour, true); number(4, window.from.minute, true); number(5, window.to.hour, true); number(6, window.to.minute, true)
        number(7, steps); number(8, if (on) 11 else 10)
        noon.forEachIndexed { i, v -> number(9 + i, v, true) }
    }

    companion object {
        fun from(frame: EAFrame): MoveReminder {
            val f = frame.fields
            val on = f[8] == 11 || f[8] == 1
            // Never set up: the defaults, not a reminder every 0 minutes.
            if (f[1] == 0) return MoveReminder()
            return MoveReminder(on, f[1], TimeWindow.of(f[3], f[4], f[5], f[6]), f[2], f[7], (9..13).map { f[it] })
        }
    }
}

/** A nudge to drink water (message 45, type 0). */
data class WaterReminder(val on: Boolean = false, val minutes: Int = 60, val window: TimeWindow = daytime, val days: Int = EVERY_DAY, val cups: Int = 1) {
    fun frame() = EAFrame(45) {
        number(1, 0, true); number(2, if (on) 1 else 0, true); number(3, minutes); number(4, days)
        number(5, window.from.hour, true); number(6, window.from.minute, true); number(7, window.to.hour, true); number(8, window.to.minute, true)
        number(10, cups)
    }

    companion object {
        /** null when the frame is about another reminder. */
        fun from(frame: EAFrame): WaterReminder? {
            val f = frame.fields
            if (f[1] != 0) return null
            if (f[3] == 0) return WaterReminder()
            return WaterReminder(f[2] != 0, f[3], TimeWindow.of(f[5], f[6], f[7], f[8]), f[4], f[10])
        }
    }
}

/** A buzz when the heart rate at rest is out of range (message 26). */
data class HeartRateAlert(val on: Boolean = false, val high: Int = 160, val low: Int = 45) {
    fun frame() = EAFrame(26) { number(1, if (on) 1 else 0, true); number(2, high); number(3, low) }

    companion object {
        fun from(frame: EAFrame) = frame.fields.let { f -> HeartRateAlert(f[1] != 0, if (f[2] == 0) 160 else f[2], if (f[3] == 0) 45 else f[3]) }
    }
}

/** Message 13: [now] is the watch's own switch; the schedule only counts while that one is off. */
data class DoNotDisturb(val scheduled: Boolean = false, val window: TimeWindow = TimeWindow(LocalTime.of(22, 0), LocalTime.of(7, 0)), val now: Boolean = false) {
    fun frame() = EAFrame(13) {
        number(1, if (scheduled) 1 else 0, true)
        number(2, window.from.hour, true); number(3, window.from.minute, true); number(4, window.to.hour, true); number(5, window.to.minute, true)
        number(6, if (now) 1 else 0, true)
    }

    companion object {
        fun from(frame: EAFrame): DoNotDisturb {
            val f = frame.fields
            val window = TimeWindow.of(f[2], f[3], f[4], f[5])
            return DoNotDisturb(f[1] != 0, if (window.from == window.to) DoNotDisturb().window else window, f[6] != 0)
        }
    }
}

fun setScreenTimeout(seconds: Int) = EAFrame(8) { number(1, seconds) }
fun setRaiseToWake(on: Boolean) = EAFrame(28) { number(1, if (on) 1 else 0, true) }
