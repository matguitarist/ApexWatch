package io.github.matguitarist.apexwatch

import io.github.matguitarist.apexwatch.core.*
import java.io.File
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneOffset
import java.time.ZonedDateTime
import kotlinx.serialization.json.*
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class HealthTest {
    @get:Rule val folder = TemporaryFolder()

    private fun at(day: Int, hour: Int = 0, minute: Int = 0) =
        LocalDateTime.of(2026, 12, day, hour, minute).toEpochSecond(ZoneOffset.UTC).toInt()
    private fun analytics(data: HealthDatabase) = HealthAnalytics(data, ZoneOffset.UTC)
    private val day21 = LocalDate.of(2026, 12, 21)

    /** The same cases as the Swift tests. */
    @Test fun sharedCases() {
        val cases = Json.parseToJsonElement(File("../../shared/health-cases.json").readText()).jsonObject["cases"]!!.jsonArray
        assertTrue(cases.size >= 8)
        for (case in cases.map { it.jsonObject }) {
            val name = case["name"]!!.jsonPrimitive.content
            val frame = FrameBuffer().append(case["frame"]!!.jsonPrimitive.content.unhex()!!).single()
            assertEquals(name, case["ack"]!!.jsonPrimitive.content, HealthHistory.acknowledgement(frame).encode().hex())
            val got = Json.parseToJsonElement(HealthDatabase().merge(HealthHistory.from(frame)!!).json()).jsonObject
            val expect = case["expect"]!!.jsonObject
            for (key in listOf("activity", "heartRate", "restingHeartRate", "oxygen", "stress", "sleep", "workouts")) {
                assertEquals("$name $key", expect[key] ?: JsonArray(emptyList()), got[key])
            }
        }
    }

    @Test fun framesArriveInPieces() {
        val frame = EAFrame(5) { number(1, 300) }
        val bytes = byteArrayOf(1, 2) + frame.encode() + frame.encode()
        val buffer = FrameBuffer()
        assertEquals(listOf(frame, frame), bytes.flatMap { buffer.append(byteArrayOf(it)) })
    }

    @Test fun recordsSurviveACrashBeforeTheSave() {
        val frame = EAFrame(3003) { message(2) { number(1, at(21)); number(2, 70) } }
        HealthStore(folder.root).record(frame)
        val store = HealthStore(folder.root)
        val loaded = store.load()
        assertEquals(listOf(Reading(at(21), 70)), loaded.heartRate)
        store.save(loaded)
        assertFalse(store.journal.exists())
        // A lost or damaged file is rebuilt from the archive, and the damaged one kept.
        store.file.writeText("{")
        assertEquals(loaded, HealthStore(folder.root).load())
        assertTrue(folder.root.list()!!.any { it.startsWith("health.damaged") })
    }

    @Test fun mergingTwiceAddsNothing() {
        val data = HealthDatabase().merge(HealthHistory.HeartRate(listOf(Reading(3, 60), Reading(1, 50))))
            .merge(DayTotal("2026-12-21", 10, 1, 1, 1)).copy(goals = DailyGoals())
        assertEquals(listOf(1, 3), data.heartRate.map { it.t })
        assertEquals(data, data.merge(data))
        assertEquals(data, HealthDatabase.parse(data.json()))
        assertEquals(20, data.merge(DayTotal("2026-12-21", 20, 0, 0, 0)).totals.single().steps)
        assertThrows(Exception::class.java) { HealthDatabase.parse("{}") }
    }

    @Test fun nightsAreFiledUnderTheMorning() {
        val marks = listOf(SleepMark(at(20, 23), 4), SleepMark(at(21, 1), 5), SleepMark(at(21, 2), 2), SleepMark(at(21, 2, 10), 3), SleepMark(at(21, 3), 6))
        val a = analytics(HealthDatabase(sleep = marks))
        assertEquals((3 * 60 + 50) * 60.0, a.value(HealthMetric.Sleep, day21)!!, 0.0)
        assertNull(a.value(HealthMetric.Sleep, day21.minusDays(1)))
        assertEquals(600, a.mainSleep(day21)!!.seconds(SleepStage.Awake))
    }

    @Test fun daysBucketsAndGoals() {
        val a = analytics(HealthDatabase(
            activity = listOf(ActivityRecord(at(20, 9), 5000, 0, 0, 0, 0), ActivityRecord(at(21, 9), 3000, 0, 0, 0, 0)),
            heartRate = listOf(Reading(at(21, 9), 60), Reading(at(21, 9, 30), 80)),
            totals = listOf(DayTotal("2026-12-21", 4500, 0, 0, 0)), goals = DailyGoals(steps = 4000),
        ))
        assertEquals(4500.0, a.value(HealthMetric.Steps, day21)!!, 0.0)
        assertEquals(listOf(5000.0, 4500.0), a.buckets(HealthMetric.Steps, HealthRange.Week, day21).map { it.value })
        assertEquals(HealthBucket(LocalDateTime.of(2026, 12, 21, 9, 0), 70.0, 60.0, 80.0), a.buckets(HealthMetric.HeartRate, HealthRange.Day, day21).single())
        assertEquals(4750.0, a.buckets(HealthMetric.Steps, HealthRange.Year, day21).single().value, 0.0)
        assertEquals(2, a.streak(HealthMetric.Steps, 4000.0, day21))
        assertEquals(DaySpan(LocalDate.of(2026, 1, 1), LocalDate.of(2026, 12, 31)), a.span(HealthRange.Year, day21))
    }

    @Test fun watchMessages() {
        val time = setTime(ZonedDateTime.of(2026, 12, 21, 8, 0, 0, 0, ZoneOffset.ofHoursMinutes(-3, -30)), true).fields
        assertEquals(listOf(2026, 12, 21, 8, 0, 0, 1, 2, 3, 30), (1..10).map { time[it] })
        val goals = DailyGoals(7000, 500_000, 5000, 1800, 28_800)
        assertEquals(goals, DailyGoals.from(goals.frame()))
        assertEquals(Monitoring.recommended, Monitoring.recommended.frames().fold(Monitoring()) { m, f -> m.reading(f) })
        assertEquals(PhoneRequest.FindPhone, PhoneRequest.from(EAFrame(2001)))
        assertEquals("é", "éé".clipped(3))
        val alert = Protobuf.decode(WatchAlert(7, 13, "Ana", "Salut", "20261221T080000").add().payload)
        assertEquals(listOf(1, 3, 4, 5, 6), alert.map { it.number })
        // A negative int32 is ten bytes, as in protobuf.
        assertEquals("10fbffffffffffffffff01", ProtoWriter().number(2, -5).toByteArray().hex())
    }

    /** The same nights as the Swift tests. */
    @Test fun sharedInsights() {
        for (case in Json.parseToJsonElement(File("../../shared/insight-cases.json").readText()).jsonObject["cases"]!!.jsonArray.map { it.jsonObject }) {
            val name = case["name"]!!.jsonPrimitive.content
            val want = case["expect"]!!.jsonObject
            fun int(key: String) = want[key]?.jsonPrimitive?.content?.toInt()
            val health = HealthAnalytics(HealthDatabase.parse(case["database"].toString()), java.time.ZoneOffset.UTC)
            val date = LocalDate.parse(case["day"]!!.jsonPrimitive.content)
            val score = health.sleepScore(date)!!
            assertEquals(name, SleepScore(int("duration")!!, int("bedtime"), int("interruptions")!!), score)
            assertEquals(name, int("total"), score.total)
            assertEquals(name, want["level"]!!.jsonPrimitive.content, score.level.name.lowercase())
            assertEquals(name, want["usualBedtime"]?.jsonPrimitive?.content?.toDouble(), health.usualBedtime(date))
            val nights = want["vitals"]!!.jsonArray.map { it.jsonObject }
            val vitals = health.vitals(date)
            assertEquals(name, nights.size, vitals.size)
            for ((got, night) in vitals.zip(nights)) {
                fun number(key: String) = night[key]?.jsonPrimitive?.content?.toDouble() ?: 0.0
                assertEquals(name, night["kind"]!!.jsonPrimitive.content, got.kind.name.replaceFirstChar { it.lowercase() })
                assertEquals(name, number("value"), got.value, 0.001)
                assertEquals(name, number("low"), got.range?.start ?: 0.0, 0.001)
                assertEquals(name, number("high"), got.range?.endInclusive ?: 0.0, 0.001)
                assertEquals(name, night["status"]?.jsonPrimitive?.content, got.status?.name?.lowercase())
            }
            val best = want["bestSteps"]!!.jsonObject
            assertEquals(name, BestDay(LocalDate.parse(best["day"]!!.jsonPrimitive.content), best["value"]!!.jsonPrimitive.content.toDouble()), health.best(HealthMetric.Steps))
        }
        assertNull(HealthAnalytics(HealthDatabase()).best(HealthMetric.Steps))
    }

    @Test fun alarmsRoundTrip() {
        val alarm = Alarm(3, 6, 0, days = 0b0111110, label = "Travail", snoozeMinutes = 5)
        val sent = alarm.edit()
        assertEquals(22, sent.id)
        assertEquals(1, sent.fields[1])
        assertEquals(3, sent.fields[2])
        assertEquals(listOf(alarm), Alarm.list(sent))
        // Adding carries no id: the watch gives one.
        assertEquals(0, alarm.copy(id = 0).add().fields[2])
        assertEquals(2, alarm.delete().fields[1])
        // Reminders that aren't alarms are left alone, and an empty list is a list.
        assertEquals(emptyList<Alarm>(), Alarm.list(EAFrame(22) { message(3) { number(1, 3); number(3, 9) } }))
        assertEquals(emptyList<Alarm>(), Alarm.list(EAFrame(22)))
    }

    @Test fun oneTimeAlarmsGetTheNextDay() {
        val now = LocalDateTime.of(2026, 12, 31, 8, 0)
        assertEquals(LocalDate.of(2026, 12, 31), Alarm(hour = 9).scheduled(now).date)
        assertEquals(LocalDate.of(2027, 1, 1), Alarm(hour = 7).scheduled(now).date)
        assertEquals(LocalDate.of(2027, 1, 1), Alarm(hour = 8).scheduled(now).date)
        assertNull(Alarm(hour = 9, days = 1, date = LocalDate.of(2026, 1, 1)).scheduled(now).date)
    }

    @Test fun remindersKeepWhatTheyDontShow() {
        val move = MoveReminder(true, 45, TimeWindow.of(8, 30, 0, 0), 62, 30, listOf(1, 12, 0, 13, 0))
        assertEquals(move, MoveReminder.from(move.frame()))
        assertEquals(11, move.frame().fields[8])
        assertEquals(10, move.copy(on = false).frame().fields[8])
        assertEquals(MoveReminder(), MoveReminder.from(EAFrame(18)))
        val water = WaterReminder(true, 90, TimeWindow.of(0, 0, 22, 15), 127, 2)
        assertEquals(water, WaterReminder.from(water.frame()))
        assertNull(WaterReminder.from(EAFrame(45) { number(1, 1) }))
        val alert = HeartRateAlert(true, 150, 50)
        assertEquals(alert, HeartRateAlert.from(alert.frame()))
        val quiet = DoNotDisturb(true, TimeWindow.of(23, 0, 6, 30))
        assertEquals(quiet, DoNotDisturb.from(quiet.frame()))
    }

    @Test fun forecastBecomesAWatchMessage() {
        // A real answer from Open-Meteo, for Paris.
        val json = """{"latitude":48.897175,"longitude":2.2927868,"generationtime_ms":0.16415119171142578,"utc_offset_seconds":3600,"timezone":"Europe/Paris","timezone_abbreviation":"GMT+1","elevation":36.0,"current_units":{"time":"unixtime","interval":"seconds","temperature_2m":"°C"},"current":{"time":1797911100,"interval":900,"temperature_2m":7.9},"daily_units":{"time":"unixtime","weather_code":"wmo code","temperature_2m_max":"°C","temperature_2m_min":"°C","sunrise":"unixtime","sunset":"unixtime","uv_index_max":"","relative_humidity_2m_mean":"%"},"daily":{"time":[1797894000,1797980400],"weather_code":[63,61],"temperature_2m_max":[9.5,10.8],"temperature_2m_min":[5.9,5.4],"sunrise":[1797925329,1798011757],"sunset":[1797955004,1798041437],"uv_index_max":[1.20,0.45],"relative_humidity_2m_mean":[80,83]}}"""
        val weather = io.github.matguitarist.apexwatch.watch.WeatherSource.parse(json, "Paris")
        assertEquals(2, weather.days.size)
        assertTrue(weather.days.all { it.low <= it.high && it.sunrise < it.sunset && it.humidity in 1..100 })
        val fields = Protobuf.decode(weather.frame().payload)
        assertEquals("Paris", fields.first { it.number == 3 }.text)
        assertEquals(2, fields.count { it.number == 4 })
        assertEquals(listOf(0, 2, 6, 10, 5), listOf(0, 3, 65, 75, 95).map(Weather::sky))
    }

    @Test fun dialUploadsAreChecked() {
        assertEquals(0x29B1, DialUpload.crc16("123456789".toByteArray()))
        assertNull(DialUpload.from(ByteArray(0x3000)))
        val file = ByteArray(0x3000).also { it[2] = 0xA0.toByte(); it[3] = 0x06 }
        assertEquals("9990001000000000001", DialUpload.from(file)!!.body.copyOfRange(0x68, 0x68 + 19).decodeToString())
    }
}
