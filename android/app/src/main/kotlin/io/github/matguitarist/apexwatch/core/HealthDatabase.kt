package io.github.matguitarist.apexwatch.core

import java.io.File
import java.io.FileOutputStream
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/** Every health record, sorted by time with one record per moment. Also the export format, shared with the Mac. */
@Serializable
data class HealthDatabase(
    val version: Int = 1,
    val activity: List<ActivityRecord> = emptyList(),
    val heartRate: List<Reading> = emptyList(),
    val restingHeartRate: List<Reading> = emptyList(),
    val oxygen: List<Reading> = emptyList(),
    val stress: List<Reading> = emptyList(),
    val sleep: List<SleepMark> = emptyList(),
    val workouts: List<Workout> = emptyList(),
    val totals: List<DayTotal> = emptyList(),
    val goals: DailyGoals? = null,
) {
    val isEmpty get() = copy(goals = null, version = 1) == HealthDatabase()

    fun merge(history: HealthHistory): HealthDatabase = when (history) {
        is HealthHistory.Activity -> copy(activity = activity.merged(history.records))
        is HealthHistory.Sleep -> copy(sleep = sleep.merged(history.records))
        is HealthHistory.HeartRate -> copy(heartRate = heartRate.merged(history.records))
        is HealthHistory.Workouts -> copy(workouts = workouts.merged(history.records))
        is HealthHistory.Oxygen -> copy(oxygen = oxygen.merged(history.records))
        is HealthHistory.Stress -> copy(stress = stress.merged(history.records))
        is HealthHistory.RestingHeartRate -> copy(restingHeartRate = restingHeartRate.merged(history.records))
        is HealthHistory.Other -> this
    }

    /** Adds another copy of the data, such as an export from the Mac. */
    fun merge(other: HealthDatabase): HealthDatabase = other.totals.fold(
        copy(
            activity = activity.merged(other.activity),
            heartRate = heartRate.merged(other.heartRate),
            restingHeartRate = restingHeartRate.merged(other.restingHeartRate),
            oxygen = oxygen.merged(other.oxygen),
            stress = stress.merged(other.stress),
            sleep = sleep.merged(other.sleep),
            workouts = workouts.merged(other.workouts),
            goals = goals ?: other.goals,
        ),
    ) { data, total -> data.merge(total) }

    /** A day's totals only grow. */
    fun merge(total: DayTotal): HealthDatabase {
        val old = totals.firstOrNull { it.day == total.day } ?: return copy(totals = (totals + total).sortedBy { it.day })
        val best = DayTotal(old.day, maxOf(old.steps, total.steps), maxOf(old.cal, total.cal), maxOf(old.cm, total.cm), maxOf(old.sec, total.sec))
        return copy(totals = totals.map { if (it.day == best.day) best else it })
    }

    fun json(): String = format.encodeToString(serializer(), this)

    companion object {
        // Swift reads every key, so defaults are written too; a missing goal is left out.
        private val format = Json { encodeDefaults = true; explicitNulls = false; ignoreUnknownKeys = true }

        /** Throws when the text isn't an export. */
        fun parse(json: String): HealthDatabase = format.decodeFromString(serializer(), json).also {
            require(it.version == 1 && "\"heartRate\"" in json)
        }
    }
}

/** A record at a time already known replaces the old one, so a repeated upload adds nothing. */
private fun <R : HealthRecord> List<R>.merged(new: List<R>): List<R> {
    if (new.isEmpty()) return this
    if (isNotEmpty() && new.minOf { it.t } > last().t) return this + emptyList<R>().merged(new)
    val byTime = LinkedHashMap<Int, R>(size + new.size)
    for (r in this) byTime[r.t] = r
    for (r in new) byTime[r.t] = r
    return byTime.values.sortedBy { it.t }
}

/**
 * Where health data lives: health.json with the records, health.journal with raw frames not yet
 * saved in it, and health.archive with all the older frames.
 *
 * The watch forgets a frame once it is acknowledged, so the journal is flushed to disk first.
 */
class HealthStore(private val folder: File) {
    val file = File(folder, "health.json")
    val journal = File(folder, "health.journal")
    val archive = File(folder, "health.archive")

    /** The saved records plus anything in the journal that a crash kept out of them. */
    @Synchronized
    fun load(): HealthDatabase {
        val saved = runCatching { HealthDatabase.parse(file.readText()) }.getOrNull()
        if (saved == null && file.exists()) {
            // Unreadable: keep it aside so the next save can't destroy it.
            file.renameTo(File(folder, "health.damaged-${System.currentTimeMillis() / 1000}.json"))
        }
        val frames = (if (saved == null) frames(archive) else emptyList()) + frames(journal)
        return frames.mapNotNull(HealthHistory::from).fold(saved ?: HealthDatabase()) { data, history -> data.merge(history) }
    }

    @Synchronized
    fun save(database: HealthDatabase) {
        folder.mkdirs()
        val fresh = File(folder, "health.json.new")
        FileOutputStream(fresh).use { it.write(database.json().toByteArray()); it.fd.sync() }
        Files.move(fresh.toPath(), file.toPath(), StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING)
        if (journal.length() > 0) {
            append(journal.readBytes(), archive)
            journal.delete()
        }
    }

    /** Adds a raw frame and returns once it is on disk. */
    @Synchronized
    fun record(frame: EAFrame) = append("$frame\n".toByteArray(), journal)

    private fun append(data: ByteArray, to: File) {
        folder.mkdirs()
        FileOutputStream(to, true).use { it.write(data); it.fd.sync() }
    }

    private fun frames(file: File): List<EAFrame> {
        if (!file.exists()) return emptyList()
        return file.readLines().mapNotNull { line ->
            val parts = line.split(" ")
            val id = parts[0].toIntOrNull() ?: return@mapNotNull null
            parts.getOrElse(1) { "" }.unhex()?.let { EAFrame(id, it) }
        }
    }
}
