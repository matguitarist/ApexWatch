package io.github.matguitarist.apexwatch.ble

import android.Manifest.permission.BLUETOOTH_CONNECT
import android.Manifest.permission.BLUETOOTH_SCAN
import android.annotation.SuppressLint
import android.bluetooth.*
import android.bluetooth.le.*
import android.content.Context
import android.content.pm.PackageManager
import android.util.Log
import io.github.matguitarist.apexwatch.core.EAFrame
import io.github.matguitarist.apexwatch.core.FrameBuffer
import java.util.UUID
import kotlinx.coroutines.*
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

enum class LinkState { Off, BluetoothOff, NoPermission, Searching, NotFound, Connecting, Ready }

/**
 * The Bluetooth connection: finds the watch, keeps it connected, and carries whole frames.
 * Everything here runs on the scope's one thread, except Android's callbacks, which hand over to it.
 */
@SuppressLint("MissingPermission") // allowed() is checked before every start
class WatchLink(private val context: Context, private val scope: CoroutineScope) {
    private val manager = context.getSystemService(BluetoothManager::class.java)
    private val _state = MutableStateFlow(LinkState.Off)
    val state: StateFlow<LinkState> = _state

    /** Frames from the watch with their channel, in order. */
    val frames = Channel<Pair<String, EAFrame>>(Channel.UNLIMITED)

    private var wanted = false
    private var address: String? = null
    private var gatt: BluetoothGatt? = null
    private var mtu = 23
    private var characteristics = emptyMap<String, BluetoothGattCharacteristic>()
    private val buffers = mutableMapOf<String, FrameBuffer>()
    private val writing = Mutex()
    /** Android runs one GATT operation at a time; this completes when the current one ends. */
    private var operation: CompletableDeferred<Boolean>? = null
    private var searching: Job? = null
    var onFound: (String) -> Unit = {}

    fun allowed() = listOf(BLUETOOTH_CONNECT, BLUETOOTH_SCAN).all { context.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }

    /** Connects now, and again whenever the watch comes back in range. */
    fun start(address: String?) { scope.launch { begin(address) } }

    private fun begin(address: String?) {
        wanted = true
        this.address = address ?: this.address.takeIf { gatt != null }
        val trying = _state.value == LinkState.Connecting && gatt != null || searching?.isActive == true
        if (_state.value == LinkState.Ready || trying) return
        close()
        when {
            !allowed() -> _state.value = LinkState.NoPermission
            manager.adapter?.isEnabled != true -> _state.value = LinkState.BluetoothOff
            address == null -> search()
            else -> open(address, patient = false)
        }
    }

    fun stop() {
        scope.launch {
            wanted = false
            close()
            address = null
            _state.value = LinkState.Off
        }
    }

    /** Drops the connection and makes a new one. */
    fun restart() {
        scope.launch {
            close()
            _state.value = LinkState.Connecting
            delay(1500)
            if (wanted) begin(address)
        }
    }

    private fun search() {
        val scanner = manager.adapter.bluetoothLeScanner ?: return
        _state.value = LinkState.Searching
        val found = CompletableDeferred<BluetoothDevice>()
        val callback = object : ScanCallback() {
            override fun onScanResult(type: Int, result: ScanResult) {
                val name = result.scanRecord?.deviceName ?: result.device.name ?: ""
                val services = result.scanRecord?.serviceUuids.orEmpty().map { it.uuid }
                if (name.contains("Apex", ignoreCase = true) || uuid("8800") in services) found.complete(result.device)
            }
        }
        searching = scope.launch {
            scanner.startScan(null, ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(), callback)
            val device = try { withTimeoutOrNull(30_000) { found.await() } } finally { runCatching { scanner.stopScan(callback) } }
            if (device == null) { _state.value = LinkState.NotFound; return@launch }
            address = device.address
            onFound(device.address)
            open(device.address, patient = false)
        }
    }

    /** A patient connection waits for the watch without a time limit and costs little battery. */
    private fun open(address: String, patient: Boolean) {
        _state.value = LinkState.Connecting
        val device = manager.adapter.getRemoteDevice(address)
        gatt = device.connectGatt(context, patient, callback, BluetoothDevice.TRANSPORT_LE)
    }

    private fun close() {
        searching?.cancel()
        searching = null
        operation?.complete(false)
        operation = null
        characteristics = emptyMap()
        buffers.clear()
        mtu = 23
        gatt?.let { it.disconnect(); it.close() }
        gatt = null
    }

    private val callback = object : BluetoothGattCallback() {
        override fun onConnectionStateChange(g: BluetoothGatt, status: Int, newState: Int) {
            if (g !== gatt) return
            Log.i(TAG, "connection state $newState, status $status")
            if (newState == BluetoothProfile.STATE_CONNECTED) {
                scope.launch { setUp(g) }
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                scope.launch {
                    if (g !== gatt) return@launch
                    close()
                    _state.value = LinkState.Connecting
                    delay(1000)
                    val address = address
                    if (!wanted || gatt != null) return@launch
                    if (manager.adapter?.isEnabled != true) _state.value = LinkState.BluetoothOff
                    else if (address != null) open(address, patient = true)
                }
            }
        }

        override fun onMtuChanged(g: BluetoothGatt, value: Int, status: Int) {
            if (status == BluetoothGatt.GATT_SUCCESS) mtu = value
            operation?.complete(true)
        }
        override fun onServicesDiscovered(g: BluetoothGatt, status: Int) { operation?.complete(status == BluetoothGatt.GATT_SUCCESS) }
        override fun onDescriptorWrite(g: BluetoothGatt, d: BluetoothGattDescriptor, status: Int) { operation?.complete(status == BluetoothGatt.GATT_SUCCESS) }
        override fun onCharacteristicWrite(g: BluetoothGatt, c: BluetoothGattCharacteristic, status: Int) {
            if (status != BluetoothGatt.GATT_SUCCESS) Log.w(TAG, "write to ${c.uuid} refused: $status")
            operation?.complete(status == BluetoothGatt.GATT_SUCCESS)
        }

        override fun onCharacteristicChanged(g: BluetoothGatt, c: BluetoothGattCharacteristic, value: ByteArray) {
            if (g !== gatt) return
            val channel = c.uuid.toString().substring(4, 8)
            for (frame in buffers.getOrPut(channel, ::FrameBuffer).append(value)) frames.trySend(channel to frame)
        }
    }

    private suspend fun setUp(g: BluetoothGatt) {
        val ready = writing.withLock {
            run(5_000) { g.requestMtu(247) }
            if (!run(15_000) { g.discoverServices() }) return@withLock false
            characteristics = listOf("8800", "9900").mapNotNull { g.getService(uuid(it)) }.flatMap { it.characteristics }
                .associateBy { it.uuid.toString().substring(4, 8) }
            listOf("8801", "8802", "8803", "9901").mapNotNull { characteristics[it] }.all { c ->
                g.setCharacteristicNotification(c, true)
                val descriptor = c.getDescriptor(uuid("2902")) ?: return@all false
                run(5_000) { g.writeDescriptor(descriptor, BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE) == BluetoothStatusCodes.SUCCESS }
            } && "8801" in characteristics
        }
        if (g !== gatt) return
        Log.i(TAG, "set up: $ready, mtu $mtu")
        if (ready) _state.value = LinkState.Ready else restart()
    }

    private suspend fun run(timeout: Long, start: () -> Boolean): Boolean {
        val done = CompletableDeferred<Boolean>()
        operation = done
        return start() && withTimeoutOrNull(timeout) { done.await() } == true
    }

    /** Sends a frame; false when the watch didn't take it. */
    suspend fun send(frame: EAFrame, channel: String = "8801") = write(channel, frame.encode())

    suspend fun write(channel: String, data: ByteArray): Boolean = writing.withLock {
        val c = characteristics[channel] ?: return false
        val confirmed = !channel.startsWith("99") && c.properties and BluetoothGattCharacteristic.PROPERTY_WRITE != 0
        val type = if (confirmed) BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT else BluetoothGattCharacteristic.WRITE_TYPE_NO_RESPONSE
        val size = (mtu - 3).coerceIn(20, 241)
        for (start in data.indices step size) {
            val piece = data.copyOfRange(start, minOf(start + size, data.size))
            val sent = run(5_000) { gatt?.writeCharacteristic(c, piece, type) == BluetoothStatusCodes.SUCCESS }
            if (!sent) return false
        }
        true
    }

    companion object {
        private const val TAG = "WatchLink"
        fun uuid(short: String): UUID = UUID.fromString("0000$short-0000-1000-8000-00805f9b34fb")
    }
}
