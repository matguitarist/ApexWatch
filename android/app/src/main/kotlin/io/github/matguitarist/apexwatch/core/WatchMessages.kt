package io.github.matguitarist.apexwatch.core

import java.time.ZonedDateTime
import kotlin.math.abs
import kotlinx.serialization.Serializable

// Commands and settings on channel 8801. Field numbers come from the public East Apex SDK.

data class WatchInfo(val serial: String, val model: String, val firmware: String) {
    companion object {
        fun from(frame: EAFrame): WatchInfo {
            val f = Protobuf.decode(frame.payload)
            fun text(n: Int) = f.firstOrNull { it.number == n }?.text.orEmpty()
            return WatchInfo(text(1), text(2), text(3))
        }
    }
}

data class Battery(val charging: Boolean, val level: Int) {
    companion object { fun from(frame: EAFrame) = Battery(frame.fields[1] != 0, frame.fields[2].coerceIn(0, 100)) }
}

fun setTime(now: ZonedDateTime, is24Hour: Boolean) = EAFrame(5) {
    val offset = now.offset.totalSeconds
    number(1, now.year); number(2, now.monthValue); number(3, now.dayOfMonth)
    number(4, now.hour, true); number(5, now.minute, true); number(6, now.second, true)
    number(7, if (is24Hour) 1 else 0, true)
    number(8, if (offset >= 0) 1 else 2)
    number(9, abs(offset) / 3600, true)
    number(10, abs(offset) / 60 % 60)
}

/** The JSON names are the Mac's. Energy is in cal, 1000 to a kcal. */
@Serializable
data class DailyGoals(
    val steps: Int = 8000, val calories: Int = 400_000, val distanceMeters: Int = 5000,
    val sportSeconds: Int = 1800, val sleepSeconds: Int = 28_800,
) {
    fun frame() = EAFrame(15) {
        listOf(steps, calories, distanceMeters, sportSeconds, sleepSeconds).forEachIndexed { i, goal ->
            message(i + 1) { number(1, 1); number(2, goal, true) }
        }
    }

    companion object {
        fun from(frame: EAFrame): DailyGoals {
            val f = Protobuf.decode(frame.payload)
            fun goal(n: Int) = f.firstOrNull { it.number == n }?.bytes?.let { Fields(it)[2] } ?: 0
            return DailyGoals(goal(1), goal(2), goal(3), goal(4), goal(5))
        }
    }
}

/** What the watch measures by itself: heart rate (17), oxygen during sleep (50) and stress (51). */
data class Monitoring(val heartRateMinutes: Int = 0, val sleepOxygen: Boolean = false, val stress: Boolean = false) {
    fun reading(frame: EAFrame): Monitoring = when (frame.id) {
        17 -> copy(heartRateMinutes = frame.fields[1])
        50 -> copy(sleepOxygen = frame.fields[1] != 0)
        51 -> copy(stress = frame.fields[1] != 0)
        else -> this
    }

    fun frames(): List<EAFrame> {
        fun toggle(id: Int, on: Boolean) = EAFrame(id) { if (on) { number(1, 1); number(2, 30) } }
        return listOf(EAFrame(17) { number(1, heartRateMinutes) }, toggle(50, sleepOxygen), toggle(51, stress))
    }

    val isOff get() = this == Monitoring()

    companion object { val recommended = Monitoring(10, sleepOxygen = true, stress = true) }
}

enum class Vibration(val code: Int) {
    Light(0), Medium(1), Strong(2), Off(3);

    fun frame() = EAFrame(53) { number(1, code) }

    companion object { fun from(frame: EAFrame) = entries.firstOrNull { it.code == frame.fields[1] } ?: Medium }
}

fun setBrightness(percent: Int) = EAFrame(7) { number(1, percent.coerceIn(10, 100)) }
fun findWatch(on: Boolean) = EAFrame(12) { number(1, if (on) 10 else 11) }

/** What the watch asks of the phone (message 2001 on 8802). */
enum class PhoneRequest(val code: Int) {
    FindPhone(0), StopFindPhone(1), Weather(5), UploadFinished(8), AcceptCall(16), RejectCall(17);

    companion object {
        fun from(frame: EAFrame) = if (frame.id != 2001) null else entries.firstOrNull { it.code == frame.fields[1] }
    }
}

/** Something to show on the watch (message 19). */
data class WatchAlert(val id: Int, val kind: Int, val title: String, val body: String, val date: String) {
    fun add() = EAFrame(19) {
        number(1, id); number(3, kind)
        text(4, title, 96); text(5, body, 380); text(6, date, 16)
    }

    fun remove() = EAFrame(19) { number(1, id); number(2, 2); number(3, kind) }

    companion object {
        const val INCOMING_CALL = 1
        const val MISSED_CALL = 2
        private const val OTHER = 100

        /** The watch's icon for an app. Apps it doesn't know get the plain message icon. */
        fun kind(packageName: String): Int = when (packageName) {
            "com.google.android.apps.messaging", "com.samsung.android.messaging", "com.android.mms" -> 13
            "com.google.android.gm" -> 107
            "com.tencent.mm" -> 101
            "com.facebook.katana" -> 103
            "com.twitter.android" -> 104
            "com.facebook.orca" -> 105
            "com.viber.voip" -> 108
            "com.snapchat.android" -> 109
            "com.whatsapp", "com.whatsapp.w4b" -> 110
            "com.instagram.android" -> 111
            "com.linkedin.android" -> 112
            "jp.naver.line.android" -> 113
            "com.skype.raider" -> 114
            "com.spotify.music" -> 118
            "org.telegram.messenger" -> 120
            "com.Slack" -> 124
            "com.pinterest" -> 128
            "com.google.android.youtube" -> 131
            "com.microsoft.office.outlook" -> 132
            "com.amazon.mShop.android.shopping" -> 133
            "com.discord" -> 134
            "com.github.android" -> 135
            "com.google.android.apps.maps" -> 136
            "com.reddit.frontpage" -> 138
            "com.microsoft.teams" -> 139
            "com.zhiliaoapp.musically" -> 140
            "tv.twitch.android.app" -> 141
            "com.ubercab.eats" -> 142
            "com.dd.doordash" -> 143
            "us.zoom.videomeetings" -> 147
            "com.ubercab" -> 148
            else -> OTHER
        }
    }
}

/** Message 20. Temperatures are whole degrees Celsius; the watch converts them. */
data class Weather(val place: String, val now: Int, val days: List<Day>) {
    data class Day(val code: Int, val low: Int, val high: Int, val sunrise: Int, val sunset: Int, val humidity: Int, val uv: Int)

    fun frame() = EAFrame(20) {
        number(2, now); text(3, place, 48)
        days.take(8).forEach { d ->
            message(4) {
                number(1, sky(d.code)); number(2, sky(d.code)); number(3, d.low); number(4, d.high)
                number(5, d.sunrise); number(6, d.sunset); number(7, 1)
                number(10, when { d.uv < 3 -> 0; d.uv < 6 -> 1; d.uv < 8 -> 2; d.uv < 11 -> 3; else -> 4 })
                number(11, d.humidity)
            }
        }
    }

    companion object {
        /** From the WMO weather code to the watch's picture. */
        fun sky(wmo: Int) = when (wmo) {
            0, 1 -> 0
            2 -> 1
            3 -> 2
            45, 48 -> 14
            51, 53, 55, 61, 80 -> 3
            63, 81 -> 4
            65, 82 -> 6
            56, 57, 66, 67 -> 7
            71, 77, 85 -> 8
            73 -> 9
            75, 86 -> 10
            95, 96, 99 -> 5
            else -> 1
        }
    }
}

/** A watchface file ready to send over 9901 and 9902. */
class DialUpload private constructor(private val address: Int, val body: ByteArray) {
    fun startFrame() = EAFrame(9001) {
        number(1, 7); number(3, body.size); number(4, body.size)
        long(5, crc16(body).toShort().toInt().toLong() and 0xFFFFFFFFL) // the watch wants a signed 16-bit value in 32 bits
        number(6, address); number(7, BLOCK); number(8, 1); number(9, 1)
    }

    companion object {
        const val BLOCK = 2048
        const val MAX_BYTES = 512 * 1024
        private const val FLASH_ADDRESS = 0x06A00000
        private const val ID = 0x68

        /** null when the file isn't a watchface for this watch. */
        fun from(file: ByteArray): DialUpload? {
            if (file.size <= 0x20B8 || file.size > MAX_BYTES) return null
            val address = (0..3).fold(0) { a, i -> a or ((file[i].toInt() and 0xFF) shl (8 * i)) }
            if (address != FLASH_ADDRESS) return null
            val body = file.copyOfRange(4, file.size)
            if (body[ID] == 0.toByte()) "9990001000000000001".toByteArray().copyInto(body, ID)
            return DialUpload(address, body)
        }

        fun crc16(data: ByteArray): Int {
            var crc = 0xFFFF
            for (byte in data) {
                crc = crc xor ((byte.toInt() and 0xFF) shl 8)
                repeat(8) { crc = if (crc and 0x8000 != 0) (crc shl 1) xor 0x1021 else crc shl 1 }
                crc = crc and 0xFFFF
            }
            return crc
        }
    }
}
