package io.github.matguitarist.apexwatch.health

import android.content.Context
import android.content.pm.PackageManager
import android.health.connect.HealthConnectException
import android.health.connect.HealthConnectManager
import android.health.connect.HealthPermissions
import android.health.connect.InsertRecordsResponse
import android.health.connect.datatypes.*
import android.health.connect.datatypes.units.Energy
import android.health.connect.datatypes.units.Length
import android.health.connect.datatypes.units.Percentage
import android.os.OutcomeReceiver
import android.util.Log
import io.github.matguitarist.apexwatch.Settings
import io.github.matguitarist.apexwatch.core.*
import java.time.Instant
import kotlin.coroutines.resume
import kotlinx.coroutines.suspendCancellableCoroutine

/** Copies the watch's records to Health Connect, where Google Health, Fitbit and others can read them. */
object HealthConnect {
    val permissions = listOf(
        HealthPermissions.WRITE_STEPS, HealthPermissions.WRITE_DISTANCE, HealthPermissions.WRITE_ACTIVE_CALORIES_BURNED,
        HealthPermissions.WRITE_HEART_RATE, HealthPermissions.WRITE_RESTING_HEART_RATE, HealthPermissions.WRITE_OXYGEN_SATURATION,
        HealthPermissions.WRITE_SLEEP, HealthPermissions.WRITE_EXERCISE,
    )

    private fun granted(context: Context, permission: String) = context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED
    fun allowed(context: Context) = permissions.any { granted(context, it) }

    /** Sends what is new since the last time, and the two days before again: a night can still grow. */
    suspend fun export(context: Context, settings: Settings, data: HealthDatabase) {
        if (!settings.now.healthConnect || !allowed(context)) return
        val manager = context.getSystemService(HealthConnectManager::class.java) ?: return
        val since = settings.now.exported - 2 * 86_400
        val records = records(data, since).filter { granted(context, permission(it) ?: return@filter false) }
        for (chunk in records.chunked(500)) {
            val failure = suspendCancellableCoroutine { next ->
                manager.insertRecords(chunk, Runnable::run, object : OutcomeReceiver<InsertRecordsResponse, HealthConnectException> {
                    override fun onResult(result: InsertRecordsResponse) = next.resume(null)
                    override fun onError(error: HealthConnectException) = next.resume(error)
                })
            }
            if (failure != null) { Log.w("HealthConnect", "export stopped", failure); return }
        }
        val last = listOf(data.activity, data.heartRate, data.oxygen, data.restingHeartRate, data.sleep, data.workouts).mapNotNull { it.lastOrNull()?.t }.maxOrNull()
        if (last != null) settings.change { it.copy(exported = last) }
    }

    private fun permission(record: Record) = when (record) {
        is StepsRecord -> HealthPermissions.WRITE_STEPS
        is DistanceRecord -> HealthPermissions.WRITE_DISTANCE
        is ActiveCaloriesBurnedRecord -> HealthPermissions.WRITE_ACTIVE_CALORIES_BURNED
        is HeartRateRecord -> HealthPermissions.WRITE_HEART_RATE
        is RestingHeartRateRecord -> HealthPermissions.WRITE_RESTING_HEART_RATE
        is OxygenSaturationRecord -> HealthPermissions.WRITE_OXYGEN_SATURATION
        is SleepSessionRecord -> HealthPermissions.WRITE_SLEEP
        is ExerciseSessionRecord -> HealthPermissions.WRITE_EXERCISE
        else -> null
    }

    private fun at(t: Int): Instant = Instant.ofEpochSecond(t.toLong())

    /** The same record always gets the same id, so sending it twice replaces it. */
    private fun metadata(kind: String, t: Int) = Metadata.Builder()
        .setClientRecordId("$kind-$t")
        .setClientRecordVersion(System.currentTimeMillis() / 1000)
        .setRecordingMethod(Metadata.RECORDING_METHOD_AUTOMATICALLY_RECORDED)
        .setDevice(Device.Builder().setType(Device.DEVICE_TYPE_WATCH).setModel("Apex Fit PLUS").build())
        .build()

    private fun records(data: HealthDatabase, since: Int): List<Record> = buildList {
        var before = 0
        for (a in data.activity) {
            // A record covers the time since the one before, an hour at most.
            val start = at(maxOf(before, a.t - 3600))
            val end = at(a.t)
            before = a.t
            if (a.t <= since) continue
            if (a.steps > 0) add(StepsRecord.Builder(metadata("steps", a.t), start, end, a.steps.toLong()).build())
            if (a.cm > 0) add(DistanceRecord.Builder(metadata("distance", a.t), start, end, Length.fromMeters(a.cm / 100.0)).build())
            if (a.cal > 0) add(ActiveCaloriesBurnedRecord.Builder(metadata("energy", a.t), start, end, Energy.fromCalories(a.cal.toDouble())).build())
        }
        for (r in data.heartRate) if (r.t > since) {
            val sample = HeartRateRecord.HeartRateSample(r.v.toLong(), at(r.t))
            add(HeartRateRecord.Builder(metadata("heart", r.t), at(r.t), at(r.t + 1), listOf(sample)).build())
        }
        for (r in data.restingHeartRate) if (r.t > since) add(RestingHeartRateRecord.Builder(metadata("resting", r.t), at(r.t), r.v.toLong()).build())
        for (r in data.oxygen) if (r.t > since) add(OxygenSaturationRecord.Builder(metadata("oxygen", r.t), at(r.t), Percentage.fromValue(r.v.toDouble())).build())
        for (s in HealthAnalytics.sessions(data.sleep)) if (s.end > since) {
            val stages = s.segments.map { SleepSessionRecord.Stage(at(it.start), at(it.end), stage(it.stage)) }
            add(SleepSessionRecord.Builder(metadata("sleep", s.start), at(s.start), at(s.end)).setStages(stages).build())
        }
        for (w in data.workouts) if (w.t > since && w.end > w.t) {
            add(ExerciseSessionRecord.Builder(metadata("workout", w.t), at(w.t), at(w.end), exercise(w.sport)).build())
        }
    }

    private fun stage(stage: SleepStage) = when (stage) {
        SleepStage.Awake -> SleepSessionRecord.StageType.STAGE_TYPE_AWAKE
        SleepStage.Rem -> SleepSessionRecord.StageType.STAGE_TYPE_SLEEPING_REM
        SleepStage.Light -> SleepSessionRecord.StageType.STAGE_TYPE_SLEEPING_LIGHT
        SleepStage.Deep -> SleepSessionRecord.StageType.STAGE_TYPE_SLEEPING_DEEP
    }

    private fun exercise(sport: Int) = when (Sport.of(sport)) {
        Sport.OutdoorWalk, Sport.IndoorWalk -> ExerciseSessionType.EXERCISE_SESSION_TYPE_WALKING
        Sport.OutdoorRun, Sport.TrailRun -> ExerciseSessionType.EXERCISE_SESSION_TYPE_RUNNING
        Sport.IndoorRun -> ExerciseSessionType.EXERCISE_SESSION_TYPE_RUNNING_TREADMILL
        Sport.Hike -> ExerciseSessionType.EXERCISE_SESSION_TYPE_HIKING
        Sport.Cycling -> ExerciseSessionType.EXERCISE_SESSION_TYPE_BIKING
        Sport.IndoorCycling -> ExerciseSessionType.EXERCISE_SESSION_TYPE_BIKING_STATIONARY
        Sport.OutdoorSwim -> ExerciseSessionType.EXERCISE_SESSION_TYPE_SWIMMING_OPEN_WATER
        Sport.PoolSwim -> ExerciseSessionType.EXERCISE_SESSION_TYPE_SWIMMING_POOL
        Sport.Yoga -> ExerciseSessionType.EXERCISE_SESSION_TYPE_YOGA
        Sport.Strength -> ExerciseSessionType.EXERCISE_SESSION_TYPE_STRENGTH_TRAINING
        else -> ExerciseSessionType.EXERCISE_SESSION_TYPE_OTHER_WORKOUT
    }
}
