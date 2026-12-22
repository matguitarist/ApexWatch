package io.github.matguitarist.apexwatch.watch

import android.content.Context
import android.text.format.DateFormat
import android.util.Log
import io.github.matguitarist.apexwatch.R
import io.github.matguitarist.apexwatch.Settings
import io.github.matguitarist.apexwatch.ble.LinkState
import io.github.matguitarist.apexwatch.ble.WatchLink
import io.github.matguitarist.apexwatch.core.*
import io.github.matguitarist.apexwatch.health.HealthConnect
import java.io.File
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZonedDateTime
import kotlinx.coroutines.*
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.*
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

data class WatchState(
    val info: WatchInfo? = null,
    val battery: Battery? = null,
    val monitoring: Monitoring? = null,
    val brightness: Int? = null,
    val vibration: Vibration? = null,
    // null until the watch answers: a watch without the feature never does, and the screens leave it out.
    val alarms: List<Alarm>? = null,
    val move: MoveReminder? = null,
    val water: WaterReminder? = null,
    val heartAlert: HeartRateAlert? = null,
    val quiet: DoNotDisturb? = null,
    val screenSeconds: Int? = null,
    val raiseToWake: Boolean? = null,
    /** 0 to 1 while records come in. */
    val syncing: Float? = null,
    val checking: SpotCheck? = null,
    /** 0 to 1 while a watchface goes out. */
    val uploading: Float? = null,
    val finding: Boolean = false,
)

/** Everything the app does with the watch. One for the whole app; the screens and the service share it. */
class Watch(private val context: Context, private val settings: Settings, folder: File) {
    // One thread, so frames are handled in the order they came.
    @OptIn(ExperimentalCoroutinesApi::class)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO.limitedParallelism(1))
    private val store = HealthStore(folder)
    val link = WatchLink(context, scope)

    private val _state = MutableStateFlow(WatchState())
    val state: StateFlow<WatchState> = _state
    private val database = MutableStateFlow<HealthDatabase?>(null)

    /** null until the saved records are read. */
    val health: StateFlow<HealthAnalytics?> = database.filterNotNull().map(::HealthAnalytics)
        .stateIn(CoroutineScope(SupervisorJob() + Dispatchers.Default), SharingStarted.Eagerly, null)

    /** Short messages for the person, as string resources. */
    val messages = MutableSharedFlow<Int>(extraBufferCapacity = 4)

    var onPhoneRequest: (PhoneRequest) -> Unit = {}

    private class Waiter(val matches: (String, EAFrame) -> Boolean) {
        /** null when the connection is lost first. */
        val reply = CompletableDeferred<EAFrame?>()
    }
    private val waiters = mutableListOf<Waiter>()
    private val conversation = Mutex()
    private var lastHistory = 0L
    private var saveFailed = false
    private val loading: Job

    init {
        link.onFound = { address -> settings.change { it.copy(address = address) } }
        loading = scope.launch { database.value = store.load() }
        scope.launch { for ((channel, frame) in link.frames) handle(channel, frame) }
        scope.launch {
            link.state.collect { state ->
                if (state == LinkState.Ready) scope.launch { greet() }
                else {
                    synchronized(waiters) { waiters.forEach { it.reply.complete(null) } }
                    _state.update { it.copy(finding = false, syncing = null, uploading = null) }
                }
            }
        }
    }

    // Connection

    fun connect() = link.start(settings.now.address)
    fun disconnect() = link.stop()

    /** Forgets this watch, to pair another one. Health records stay. */
    fun forget() {
        link.stop()
        settings.change { it.copy(address = null) }
        _state.value = WatchState()
    }

    private suspend fun greet() {
        delay(300)
        conversation.withLock {
            command(setTime(ZonedDateTime.now(), DateFormat.is24HourFormat(context)))
            for (id in listOf(3, 9, 15, 17, 50, 51, 7, 53, 8, 28, 22, 13, 26, 18, 45)) read(id)
        }
        sendWeather()
        if (System.currentTimeMillis() - settings.now.lastSync > SYNC_EVERY) sync()
    }

    /** Called now and then by the service: keeps the link awake and the records fresh. */
    suspend fun tick() {
        if (link.state.value != LinkState.Ready || busy()) return
        conversation.withLock { read(9) }
        if (System.currentTimeMillis() - settings.now.lastSync > SYNC_EVERY) sync()
    }

    private fun busy() = _state.value.let { it.syncing != null || it.uploading != null || it.checking != null }

    // Frames

    private suspend fun handle(channel: String, frame: EAFrame) {
        when {
            channel == "8803" -> keep(frame)
            channel == "8801" -> learn(frame)
            channel == "8802" -> PhoneRequest.from(frame)?.let { request ->
                if (request == PhoneRequest.Weather) scope.launch { sendWeather() }
                else if (request != PhoneRequest.UploadFinished) onPhoneRequest(request)
            }
        }
        val answered = synchronized(waiters) { waiters.filter { it.matches(channel, frame) } }
        answered.forEach { it.reply.complete(frame) }
    }

    /** Saves history before telling the watch it may forget it. */
    private suspend fun keep(frame: EAFrame) {
        val history = HealthHistory.from(frame) ?: return
        loading.join()
        try {
            store.record(frame)
        } catch (e: java.io.IOException) {
            // Not saved, so not acknowledged: the watch keeps it for the next sync.
            Log.e(TAG, "health frame not saved", e)
            saveFailed = true
            return
        }
        database.update { (it ?: HealthDatabase()).merge(history) }
        lastHistory = System.currentTimeMillis()
        link.send(HealthHistory.acknowledgement(frame), "8803")
    }

    private fun learn(frame: EAFrame) {
        when (frame.id) {
            3 -> _state.update { it.copy(info = WatchInfo.from(frame)) }
            9 -> _state.update { it.copy(battery = Battery.from(frame)) }
            7 -> _state.update { it.copy(brightness = frame.fields[1]) }
            53 -> _state.update { it.copy(vibration = Vibration.from(frame)) }
            22 -> _state.update { it.copy(alarms = Alarm.list(frame)) }
            18 -> _state.update { it.copy(move = MoveReminder.from(frame)) }
            45 -> WaterReminder.from(frame)?.let { water -> _state.update { it.copy(water = water) } }
            26 -> _state.update { it.copy(heartAlert = HeartRateAlert.from(frame)) }
            13 -> _state.update { it.copy(quiet = DoNotDisturb.from(frame)) }
            8 -> _state.update { it.copy(screenSeconds = frame.fields[1]) }
            28 -> _state.update { it.copy(raiseToWake = frame.fields[1] != 0) }
            17, 50, 51 -> _state.update { it.copy(monitoring = (it.monitoring ?: Monitoring()).reading(frame)) }
            15 -> database.update { (it ?: HealthDatabase()).copy(goals = DailyGoals.from(frame)) }
        }
    }

    /** Sends a frame and waits for the first frame that matches; null when none came in time. */
    private suspend fun ask(frame: EAFrame, channel: String = "8801", timeout: Long = 3000, matches: (String, EAFrame) -> Boolean): EAFrame? {
        val waiter = Waiter(matches)
        synchronized(waiters) { waiters += waiter }
        try {
            if (!link.send(frame, channel)) return null
            return withTimeoutOrNull(timeout) { waiter.reply.await() }
        } finally {
            synchronized(waiters) { waiters -= waiter }
        }
    }

    private suspend fun read(id: Int): EAFrame? = ask(EAFrame.read(id)) { c, f -> c == "8801" && (f.id == id || f.id == 1 && f.fields[1] == id) }

    /** Sends a command; true when the watch says it took it. */
    private suspend fun command(frame: EAFrame): Boolean {
        // Alarms have an answer of their own (23), with the result first.
        val reply = ask(frame) { c, f -> c == "8801" && (f.id == 1 && f.fields[1] == frame.id || frame.id == 22 && f.id == 23) }
        val taken = reply != null && reply.fields[if (reply.id == 23) 1 else 2] == 0
        Log.i(TAG, "command ${frame.id}: ${if (reply == null) "no answer" else if (taken) "taken" else "refused ${reply.fields[2]}"}")
        return taken
    }

    // Health

    fun syncNow() {
        scope.launch { if (link.state.value == LinkState.Ready) sync() else connect() }
    }

    private suspend fun sync() {
        if (busy()) return
        _state.update { it.copy(syncing = 0f) }
        loading.join()
        saveFailed = false
        val finished = try { conversation.withLock { upload() } } finally { _state.update { it.copy(syncing = null) } }
        val data = database.value ?: return
        try {
            store.save(data)
        } catch (e: java.io.IOException) {
            Log.e(TAG, "health data not saved", e)
            saveFailed = true
        }
        when {
            saveFailed -> messages.tryEmit(R.string.sync_not_saved)
            !finished -> messages.tryEmit(R.string.sync_stopped)
            else -> settings.change { it.copy(lastSync = System.currentTimeMillis()) }
        }
        Log.i(TAG, "sync finished: $finished, saved: ${!saveFailed}, activity ${data.activity.size}, heart ${data.heartRate.size}, sleep ${data.sleep.size}, workouts ${data.workouts.size}")
        HealthConnect.export(context, settings, data)
    }

    private suspend fun upload(): Boolean {
        command(setTime(ZonedDateTime.now(), DateFormat.is24HourFormat(context)))
        ask(EAFrame.read(40)) { c, f -> c == "8801" && f.id == 40 }?.let { frame ->
            database.update { (it ?: HealthDatabase()).merge(DayTotal.from(LocalDate.now().toString(), frame)) }
        }
        var silent = 0
        for (kind in HealthHistory.kinds) {
            val waiter = Waiter { c, f -> c == "8802" && PhoneRequest.from(f) == PhoneRequest.UploadFinished }
            synchronized(waiters) { waiters += waiter }
            try {
                if (!link.send(HealthHistory.request(kind))) return false
                lastHistory = System.currentTimeMillis()
                // Waits as long as records keep coming.
                while (withTimeoutOrNull(1000) { waiter.reply.await() } == null) {
                    if (link.state.value != LinkState.Ready) return false
                    if (System.currentTimeMillis() - lastHistory > 8000) break
                }
            } finally {
                synchronized(waiters) { waiters -= waiter }
            }
            if (waiter.reply.isCompleted) silent = 0 else if (++silent == 2) return false
            _state.update { it.copy(syncing = kind / 10f) }
        }
        return true
    }

    /** Takes one reading now. */
    fun check(kind: SpotCheck) {
        if (busy() || link.state.value != LinkState.Ready) return
        _state.update { it.copy(checking = kind) }
        scope.launch {
            val value = conversation.withLock {
                val reply = ask(kind.startFrame, timeout = 90_000) { c, f -> c == "8802" && kind.result(f).let { it != null && it != SpotCheck.Result.Started } }
                reply?.let { kind.result(it) as? SpotCheck.Result.Value }?.v
            }
            if (value != null) {
                val reading = listOf(Reading((System.currentTimeMillis() / 1000).toInt(), value))
                change {
                    it.merge(when (kind) {
                        SpotCheck.HeartRate -> HealthHistory.HeartRate(reading)
                        SpotCheck.Stress -> HealthHistory.Stress(reading)
                        SpotCheck.Oxygen -> HealthHistory.Oxygen(reading)
                    })
                }
            } else {
                messages.tryEmit(R.string.check_failed)
            }
            _state.update { it.copy(checking = null) }
            // After a reading the watch ignores most commands until it is connected again.
            link.restart()
        }
    }

    private suspend fun change(edit: (HealthDatabase) -> HealthDatabase) {
        loading.join()
        store.save(database.updateAndGet { edit(it ?: HealthDatabase()) }!!)
    }

    fun exportJson(): String? = database.value?.json()

    /** Adds the records of an export, from this app or the Mac's. */
    fun import(json: String) {
        scope.launch {
            val other = runCatching { HealthDatabase.parse(json) }.getOrNull()
            if (other == null) { messages.tryEmit(R.string.import_refused); return@launch }
            change { it.merge(other) }
            messages.tryEmit(R.string.import_done)
        }
    }

    /** Sample data, for screenshots of a debug copy. Nothing is saved. */
    fun show(sample: HealthDatabase, state: WatchState) {
        scope.launch { loading.join(); database.value = sample; _state.value = state }
    }

    // Settings on the watch

    fun setMonitoring(value: Monitoring) = apply(value.frames(), 17, 50, 51)
    fun setGoals(value: DailyGoals) = apply(listOf(value.frame()), 15)
    fun setVibration(value: Vibration) = apply(listOf(value.frame()), 53)
    fun setBrightness(percent: Int) = apply(listOf(io.github.matguitarist.apexwatch.core.setBrightness(percent)), 7)

    fun setMove(value: MoveReminder) = apply(listOf(value.frame()), 18)
    fun setWater(value: WaterReminder) = apply(listOf(value.frame()), 45)
    fun setHeartAlert(value: HeartRateAlert) = apply(listOf(value.frame()), 26)
    fun setQuiet(value: DoNotDisturb) = apply(listOf(value.frame()), 13)
    fun setScreenSeconds(seconds: Int) = apply(listOf(setScreenTimeout(seconds)), 8)
    fun setRaiseToWake(on: Boolean) = apply(listOf(io.github.matguitarist.apexwatch.core.setRaiseToWake(on)), 28)

    fun addAlarm(alarm: Alarm) = apply(listOf(alarm.scheduled(LocalDateTime.now()).add()), 22)
    fun editAlarm(alarm: Alarm) = apply(listOf(alarm.scheduled(LocalDateTime.now()).edit()), 22)
    fun deleteAlarm(alarm: Alarm) = apply(listOf(alarm.delete()), 22)

    fun find(on: Boolean) {
        _state.update { it.copy(finding = on) }
        scope.launch { conversation.withLock { command(findWatch(on)) } }
    }

    /** Writes settings, then reads them back so the screen shows what the watch kept. */
    private fun apply(frames: List<EAFrame>, vararg ids: Int) {
        scope.launch {
            conversation.withLock {
                val taken = frames.map { command(it) }.all { it }
                ids.forEach { read(it) }
                if (!taken) messages.tryEmit(R.string.setting_refused)
            }
        }
    }

    // Phone to watch

    fun alert(alert: WatchAlert) { scope.launch { conversation.withLock { command(alert.add()) } } }
    /** For checks of a debug copy: one short alert, taken back after a few seconds. */
    fun testAlert() {
        scope.launch {
            link.state.first { it == LinkState.Ready }
            delay(12_000)
            val alert = WatchAlert(9998, WatchAlert.kind(""), "ApexWatch", "Test", NotificationForwarder.stamp(System.currentTimeMillis()))
            conversation.withLock { command(alert.add()); delay(5000); command(alert.remove()) }
        }
    }

    fun clear(alert: WatchAlert) { scope.launch { conversation.withLock { command(alert.remove()) } } }

    suspend fun sendWeather() {
        if (!settings.now.weather || link.state.value != LinkState.Ready) return
        val weather = WeatherSource.fetch(settings.now) ?: return
        conversation.withLock { command(weather.frame()) }
    }

    fun refreshWeather() { scope.launch { sendWeather() } }

    /** Sends a watchface, block by block, as the watch asks for them. */
    fun push(file: ByteArray) {
        val dial = DialUpload.from(file)
        if (dial == null) { messages.tryEmit(R.string.face_refused); return }
        if (busy() || link.state.value != LinkState.Ready) return
        _state.update { it.copy(uploading = 0f) }
        scope.launch {
            val done = try { conversation.withLock { send(dial) } } finally { _state.update { it.copy(uploading = null) } }
            messages.tryEmit(if (done) R.string.face_done else R.string.face_failed)
        }
    }

    private suspend fun send(dial: DialUpload): Boolean {
        val replies = Channel<EAFrame>(Channel.UNLIMITED)
        val waiter = Waiter { c, f -> if (c == "9901" && f.id == 9000) replies.trySend(f); false }
        synchronized(waiters) { waiters += waiter }
        try {
            if (!link.send(dial.startFrame(), "9901")) return false
            while (true) {
                val reply = withTimeoutOrNull(20_000) { replies.receive() }?.fields ?: return false
                when (reply[2]) {
                    0, 3 -> {
                        val start = reply[3]
                        _state.update { it.copy(uploading = start / dial.body.size.toFloat()) }
                        if (start < dial.body.size) {
                            val block = dial.body.copyOfRange(start, minOf(start + DialUpload.BLOCK, dial.body.size))
                            if (!link.write("9902", block)) return false
                        }
                    }
                    5 -> return true
                    else -> return false
                }
            }
        } finally {
            synchronized(waiters) { waiters -= waiter }
        }
    }

    companion object {
        private const val TAG = "Watch"
        private const val SYNC_EVERY = 15 * 60_000L
    }
}
