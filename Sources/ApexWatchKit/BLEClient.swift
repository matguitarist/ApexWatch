import CoreBluetooth
import Foundation

public final class ApexBLEClient: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate, @unchecked Sendable {
    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var ch8801: CBCharacteristic?
    private var ch8802: CBCharacteristic?
    private var ch8803: CBCharacteristic?
    private var ch9901: CBCharacteristic?
    private var ch9902: CBCharacteristic?
    private var pendingServices = 0
    private var pendingNotify = 0
    private var readyFired = false

    private var rxBuffers: [String: FrameBuffer] = [:]
    private var onReady: (() -> Void)?
    private var onFrame: ((String, EAFrame) -> Void)?
    private var onTxFrame: ((String, EAFrame) -> Void)?
    private var onRawPacket: ((String, Data) -> Void)?
    private var onError: ((String) -> Void)?
    private var onDisconnect: ((String?) -> Void)?
    private var scanTimeout: DispatchWorkItem?
    /// A write the watch refused: the channel and why.
    public var onWriteError: ((String, String) -> Void)?

    public var isReady: Bool {
        readyFired && peripheral?.state == .connected
    }

    public override init() {
        super.init()
    }

    public func setFrameHandler(_ handler: @escaping (String, EAFrame) -> Void) {
        self.onFrame = handler
    }

    public func connect(
        timeoutSeconds: Double = 20.0,
        onReady: @escaping () -> Void,
        onFrame: @escaping (String, EAFrame) -> Void,
        onTxFrame: ((String, EAFrame) -> Void)? = nil,
        onRawPacket: ((String, Data) -> Void)? = nil,
        onDisconnect: ((String?) -> Void)? = nil,
        onError: @escaping (String) -> Void
    ) {
        self.onReady = onReady
        self.onFrame = onFrame
        self.onTxFrame = onTxFrame
        self.onRawPacket = onRawPacket
        self.onDisconnect = onDisconnect
        self.onError = onError
        self.readyFired = false
        self.pendingServices = 0
        self.pendingNotify = 0
        self.rxBuffers = [:]
        central = CBCentralManager(delegate: self, queue: nil)

        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.central.stopScan()
            if let p = self.peripheral { self.central.cancelPeripheralConnection(p) }
            self.onError?("Timed out connecting to Apex Fit PLUS watch. Wake the watch / switch dial once and retry.")
        }
        scanTimeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + timeoutSeconds, execute: work)
    }

    public func send(_ frame: EAFrame, channel: String = "8801") {
        guard let p = peripheral else { return }
        let ch: CBCharacteristic?
        switch channel {
        case "8801": ch = ch8801
        case "8802": ch = ch8802
        case "8803": ch = ch8803
        case "9901": ch = ch9901
        default: ch = ch8801
        }
        guard let targetChar = ch else { return }
        onTxFrame?(channel, frame)
        let data = frame.encode()
        let mtu = max(20, p.maximumWriteValueLength(for: .withoutResponse))
        // Commands and health acknowledgements use writes the watch confirms, so a failed one is reported.
        let confirmed = channel != "9901" && targetChar.properties.contains(.write)
        let type: CBCharacteristicWriteType = confirmed ? .withResponse : .withoutResponse
        var offset = 0
        while offset < data.count {
            let end = min(offset + mtu, data.count)
            p.writeValue(data.subdata(in: offset..<end), for: targetChar, type: type)
            offset = end
        }
    }

    public var maxWriteLength: Int {
        guard let p = peripheral else { return 20 }
        return max(20, min(241, p.maximumWriteValueLength(for: .withoutResponse)))
    }

    public func writeRaw9902(_ data: Data) {
        guard let p = peripheral, let c = ch9902 else { return }
        p.writeValue(data, for: c, type: .withoutResponse)
    }

    public func disconnect() {
        scanTimeout?.cancel()
        readyFired = false
        if let p = peripheral {
            central.cancelPeripheralConnection(p)
        }
        peripheral = nil
    }

    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            let connected = central.retrieveConnectedPeripherals(withServices: [CBUUID(string: "8800")])
            if let existing = connected.first {
                peripheral = existing
                existing.delegate = self
                central.connect(existing, options: nil)
                return
            }
            central.scanForPeripherals(withServices: nil, options: nil)
        case .poweredOff:
            onError?("Bluetooth is turned off on this Mac.")
        case .unauthorized:
            onError?("Bluetooth permission denied for this terminal.")
        case .unsupported:
            onError?("Bluetooth LE is not supported on this Mac.")
        default:
            break
        }
    }

    public func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? ""
        let svcs = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID])?.map(\.uuidString) ?? []
        if name.localizedCaseInsensitiveContains("Apex") || svcs.contains("8800") {
            self.peripheral = peripheral
            peripheral.delegate = self
            central.stopScan()
            central.connect(peripheral, options: nil)
        }
    }

    public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([CBUUID(string: "8800"), CBUUID(string: "9900")])
    }

    public func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        readyFired = false
        onError?("Failed to connect: \(error?.localizedDescription ?? "unknown")")
    }

    public func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        readyFired = false
        self.peripheral = nil
        onDisconnect?(error?.localizedDescription)
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        let services = peripheral.services ?? []
        pendingServices = services.count
        for s in services {
            peripheral.discoverCharacteristics(nil, for: s)
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for c in service.characteristics ?? [] {
            switch c.uuid.uuidString {
            case "8801": ch8801 = c; pendingNotify += 1; peripheral.setNotifyValue(true, for: c)
            case "8802": ch8802 = c; pendingNotify += 1; peripheral.setNotifyValue(true, for: c)
            case "8803": ch8803 = c; pendingNotify += 1; peripheral.setNotifyValue(true, for: c)
            case "9901": ch9901 = c; pendingNotify += 1; peripheral.setNotifyValue(true, for: c)
            case "9902": ch9902 = c
            default: break
            }
        }
        pendingServices -= 1
        checkReady()
    }

    public func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error { onWriteError?(characteristic.uuid.uuidString, error.localizedDescription) }
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        pendingNotify -= 1
        checkReady()
    }

    private func checkReady() {
        guard !readyFired, pendingServices <= 0, pendingNotify <= 0 else { return }
        readyFired = true
        scanTimeout?.cancel()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            self.onReady?()
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        let uuid = characteristic.uuid.uuidString
        onRawPacket?(uuid, data)

        for frame in rxBuffers[uuid, default: FrameBuffer()].append(data) {
            onFrame?(uuid, frame)
        }
    }
}
