import ApexWatchKit
import AppKit
import AppShellUpdates
import AppTestKit
import Foundation
import LogKit
import LogKitUI
import SwiftUI
import UniformTypeIdentifiers

enum SidebarItem: String, CaseIterable, Identifiable {
    case summary
    case activity
    case heart
    case sleep
    case vitals
    case workouts
    case watch
    case gallery
    case designer
    case log

    var id: String { rawValue }

    static let healthPages: [SidebarItem] = [.summary, .activity, .heart, .sleep, .vitals, .workouts]
    static let watchPages: [SidebarItem] = [.watch, .gallery, .designer, .log]

    var title: String {
        switch self {
        case .summary:  String(localized: "Summary")
        case .activity: String(localized: "Activity")
        case .heart:    String(localized: "Heart")
        case .sleep:    String(localized: "Sleep")
        case .vitals:   String(localized: "Vitals")
        case .workouts: String(localized: "Workouts")
        case .watch:    String(localized: "Watch")
        case .gallery:  String(localized: "Gallery")
        case .designer: String(localized: "Designer")
        case .log:      String(localized: "Activity Log")
        }
    }

    var symbol: String {
        switch self {
        case .summary:  "heart.text.square"
        case .activity: "figure.walk"
        case .heart:    "heart"
        case .sleep:    "bed.double"
        case .vitals:   "waveform.path.ecg"
        case .workouts: "figure.run"
        case .watch:    "applewatch"
        case .gallery:  "square.grid.2x2"
        case .designer: "paintbrush"
        case .log:      "list.bullet.rectangle"
        }
    }
}

enum ConnectionState: Equatable {
    case disconnected
    case connecting
    case connected
    case error(String)
}

struct UploadProgress: Equatable {
    var dialName: String
    var sentBytes: Int
    var totalBytes: Int
    var statusText: String

    var fraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, Double(sentBytes) / Double(totalBytes))
    }
}

@Observable
final class AppModel {
    let store: WatchStore
    let logModel: LogViewerModel
    let health: HealthModel

    var sidebar: SidebarItem = .summary
    var settingsTab: SettingsTab = .general
    var language: AppLanguage = AppLanguage.current {
        didSet { if language != oldValue { language.apply() } }
    }
    var checksForUpdates: Bool = AppUpdater.shared.automaticallyChecks {
        didSet { if AppUpdater.shared.isAvailable { AppUpdater.shared.automaticallyChecks = checksForUpdates } }
    }
    var packetMonitorEnabled: Bool = UserDefaults.standard.bool(forKey: "ApexWatch.packetMonitor") {
        didSet { UserDefaults.standard.set(packetMonitorEnabled, forKey: "ApexWatch.packetMonitor") }
    }

    // Watch state
    var connectionState: ConnectionState = .disconnected
    var watchInfo: WatchInfo?
    var batteryInfo: BatteryInfo?
    var watchTime: WatchTime?
    var userProfile: UserProfile?
    var dailyGoals: DailyGoals?
    var screenBrightness: ScreenBrightness = ScreenBrightness(level: 70)
    var screenTimeout: ScreenTimeout = ScreenTimeout(seconds: 10)
    var hrAlert: HeartRateAlert = HeartRateAlert(enabled: false, maxBpm: 160, minBpm: 45)
    var vibration: VibrationStrength = .medium
    var alarms: [Alarm]?
    var moveReminder: MoveReminder?
    var waterReminder: WaterReminder?
    var doNotDisturb: DoNotDisturb?
    var raiseToWake: RaiseToWake?
    var editingAlarm: AlarmDraft?
    var isFindingWatch = false
    var statusBanner: String?

    // Gallery & Designer state
    var presets: [DialDocument] = DialDocument.presets
    var customDials: [DialDocument] = []
    var activeDocument: DialDocument = DialDocument.presets[0]
    var previewState: DialPreviewState = .default
    var compiledSizeBytes: Int = 0
    var designerPreviewImage: NSImage?
    var presetPreviews: [UUID: NSImage] = [:]
    var presetSizes: [UUID: Int] = [:]
    var importedDial: DialBinary.InspectedDial?
    var importedDialName: String?
    var uploadProgress: UploadProgress?

    // Health sync state, used by AppModel+Health.
    var healthUpload = HealthUpload()
    var healthTimeouts = 0
    var healthWatchdog: Task<Void, Never>?

    /// The faces whose previews are made, as they were drawn.
    @ObservationIgnored private var compiled: [UUID: DialDocument] = [:]
    private var bleClient: ApexBLEClient?
    private var keepAliveTimer: Timer?
    private var keepAliveTicks = 0
    private var refreshWatchdog: Task<Void, Never>?
    private var activeFrameHandler: ((String, EAFrame) -> Void)?

    var isBusy: Bool {
        connectionState == .connecting || uploadProgress != nil || health.isSyncing || health.checking != nil
    }

    init(store: WatchStore) {
        self.store = store
        self.logModel = LogViewerModel(store: store.log)
        self.health = HealthModel(store: Store.makeHealthStore(), log: store.log)
        let saved = store.load()
        self.customDials = saved.customDials

        if TestRun.isSeeded() {
            seedSampleData()
        }
        rebuildPresetPreviews()
        recompileDesigner()
        store.log.post(.info, "ApexWatch launched", source: "App")
    }

    func seedSampleData() {
        connectionState = .connected
        watchInfo = WatchInfo(
            watchId: "006051250611030240",
            watchType: "Apex Fit PLUS Smart Watch",
            firmwareVersion: "AP0.1B1.0R0.3",
            userId: "2132247069345312769",
            bleMac: "45:41:93:1e:08:e0",
            lcdWidth: 240,
            lcdHeight: 280,
            previewWidth: 160,
            previewHeight: 186, // grid: ok watch hardware preview height
            previewRadius: 24,
            maxWatchSizeKB: 512,
            pixelType: 2
        )
        batteryInfo = BatteryInfo(charging: false, level: 82)
        watchTime = WatchTime(date: Date())
        userProfile = UserProfile(age: 31, heightCm: 170, weightGrams: 60000)
        dailyGoals = DailyGoals(steps: 7000, calories: 500000, distanceMeters: 5000, sportSeconds: 1800, sleepSeconds: 28800)
        screenBrightness = ScreenBrightness(level: 75)
        screenTimeout = ScreenTimeout(seconds: 10)
        hrAlert = HeartRateAlert(enabled: true, maxBpm: 165, minBpm: 45)
        alarms = [Alarm(id: 1, hour: 6, minute: 45, days: WatchDays.weekdays), Alarm(id: 2, hour: 9, days: 0b1000001, isOn: false), Alarm(id: 3, hour: 13, minute: 30)]
        moveReminder = MoveReminder()
        moveReminder?.isOn = true
        waterReminder = WaterReminder()
        doNotDisturb = DoNotDisturb()
        doNotDisturb?.isScheduled = true
        raiseToWake = RaiseToWake(isOn: true)
        health.monitoring = .recommended
        health.show(SeedData.health(goals: dailyGoals), syncedAt: Date().addingTimeInterval(-240))
        store.log.post(.info, "Connected to Apex Fit PLUS Smart Watch (AP0.1B1.0R0.3)", source: "BLE")
        store.log.post(.info, "Compiled \(presets.count) built-in watchface presets", source: "Dial")
    }

    func rebuildPresetPreviews() {
        for doc in presets + customDials where compiled[doc.id] != doc {
            compiled[doc.id] = doc
            // Drawing two dozen faces takes a moment, so it stays off the main thread.
            Task {
                let (bytes, image) = await Task.detached(priority: .userInitiated) {
                    let dial = doc.compile()
                    return (dial.binary.count, dial.preview.makeImage())
                }.value
                guard compiled[doc.id] == doc else { return }
                presetSizes[doc.id] = bytes
                presetPreviews[doc.id] = image.map { NSImage(cgImage: $0, size: NSSize(width: 240, height: 280)) }
            }
        }
    }

    func recompileDesigner() {
        let gen = activeDocument.compile(preview: previewState)
        compiledSizeBytes = gen.binary.count
        if let cg = gen.preview.makeImage() {
            designerPreviewImage = NSImage(cgImage: cg, size: NSSize(width: 240, height: 280))
        }
    }

    func pickBackgroundPhoto() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url,
              let img = NSImage(contentsOf: url),
              let cgImg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }

        // Resize / aspect-fill to 240x280 JPEG so saved custom dials stay compact
        let w = 240, h = 280
        let cw = CGFloat(w), ch = CGFloat(h)
        let iw = CGFloat(cgImg.width), ih = CGFloat(cgImg.height)
        guard iw > 0, ih > 0 else { return }
        let scale = max(cw / iw, ch / ih)
        let dw = iw * scale, dh = ih * scale
        let dx = (cw - dw) / 2.0, dy = (ch - dh) / 2.0

        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: w,
            pixelsHigh: h,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )
        if let rep, let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = ctx
            ctx.cgContext.interpolationQuality = .high
            ctx.cgContext.draw(cgImg, in: CGRect(x: dx, y: dy, width: dw, height: dh))
            NSGraphicsContext.restoreGraphicsState()
            if let jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85]) {
                activeDocument.backgroundImageData = jpeg
                recompileDesigner()
                store.log.post(.info, "Loaded background photo (\(jpeg.count) bytes)", source: "Designer")
            }
        }
    }

    func customizeInDesigner(_ doc: DialDocument) {
        var copy = doc
        copy.id = UUID()
        copy.name = "\(doc.name) Custom"
        copy.modified = Date()
        activeDocument = copy
        recompileDesigner()
        sidebar = .designer
    }

    func saveActiveDocument() {
        activeDocument.modified = Date()
        if let idx = customDials.firstIndex(where: { $0.id == activeDocument.id }) {
            customDials[idx] = activeDocument
        } else {
            customDials.insert(activeDocument, at: 0)
        }
        do {
            try store.save(WatchStoreData(customDials: customDials))
            rebuildPresetPreviews()
            statusBanner = String(localized: "Saved \"\(activeDocument.name)\" to Gallery.")
            store.log.post(.info, "Saved dial \(activeDocument.name)", source: "Designer")
        } catch {
            statusBanner = error.localizedDescription
        }
    }

    func exportActiveDialWithPanel() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "bin") ?? .data]
        panel.nameFieldStringValue = "\(activeDocument.name.lowercased().replacingOccurrences(of: " ", with: "_")).bin"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let gen = activeDocument.compile()
        do {
            try gen.binary.write(to: url)
            statusBanner = String(localized: "Exported \(url.lastPathComponent).")
            store.log.post(.info, "Exported \(url.lastPathComponent) (\(gen.binary.count) bytes)", source: "Designer")
        } catch {
            statusBanner = error.localizedDescription
        }
    }

    // MARK: - Live BLE Operations (Persistent Connection)

    func ensureConnected(onReady: @escaping (ApexBLEClient) -> Void) {
        if let client = bleClient, client.isReady {
            onReady(client)
            return
        }
        connectionState = .connecting
        statusBanner = nil
        let client = ApexBLEClient()
        bleClient = client
        client.connect(
            onReady: { [weak self] in
                guard let self else { return }
                self.connectionState = .connected
                self.startKeepAlive()
                self.store.log.post(.info, "Connected to Apex Fit PLUS (persistent BLE link)", source: "BLE")
                onReady(client)
            },
            onFrame: { [weak self] channel, frame in
                guard let self else { return }
                if self.packetMonitorEnabled {
                    let summary = Protobuf.inlineSummary(frame.payload)
                    self.store.log.post(.info, "RX [\(channel)] msg=\(frame.msgId) (\(frame.payload.count)B): \(summary)", source: "BLE-PKT")
                }
                self.receiveHealth(channel: channel, frame: frame, client: client)
                if channel == "8801" && frame.msgId == 9 {
                    self.batteryInfo = BatteryInfo(protobuf: frame.payload)
                }
                self.activeFrameHandler?(channel, frame)
            },
            onTxFrame: { [weak self] channel, frame in
                guard let self, self.packetMonitorEnabled else { return }
                let summary = Protobuf.inlineSummary(frame.payload)
                self.store.log.post(.info, "TX [\(channel)] msg=\(frame.msgId) (\(frame.payload.count)B): \(summary)", source: "BLE-PKT")
            },
            onDisconnect: { [weak self] reason in
                guard let self else { return }
                // A new connection may already have replaced this one.
                guard self.bleClient === client || self.bleClient == nil else { return }
                self.stopKeepAlive()
                self.uploadProgress = nil
                self.activeFrameHandler = nil
                self.stopHealth(String(localized: "The watch disconnected. What it sent so far is saved."))
                if let reason {
                    self.connectionState = .error(reason)
                    self.store.log.post(.warning, "Disconnected: \(reason)", source: "BLE")
                } else {
                    self.connectionState = .disconnected
                    self.store.log.post(.info, "Disconnected from watch", source: "BLE")
                }
            },
            onError: { [weak self] err in
                guard let self else { return }
                self.stopKeepAlive()
                self.uploadProgress = nil
                self.activeFrameHandler = nil
                self.stopHealth(err)
                self.connectionState = .error(err)
                self.statusBanner = err
                self.store.log.post(.error, err, source: "BLE")
            }
        )
    }

    private func startKeepAlive() {
        stopKeepAlive()
        // Gentle battery poll every 30s keeps the watch BLE link alive (like ApexWear)
        keepAliveTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let client = self.bleClient, client.isReady, self.uploadProgress == nil else { return }
                guard self.health.checking == nil else { return }
                client.send(.getRequest(targetMsgId: 9))
                self.keepAliveTicks += 1
                // Every 15 minutes, so today's numbers stay current.
                if self.keepAliveTicks % 30 == 0 { self.syncHealth() }
            }
        }
    }

    private func stopKeepAlive() {
        keepAliveTimer?.invalidate()
        keepAliveTimer = nil
    }

    func disconnectWatch() {
        stopKeepAlive()
        stopHealth(String(localized: "The watch disconnected. What it sent so far is saved."))
        isFindingWatch = false
        activeFrameHandler = nil
        uploadProgress = nil
        bleClient?.disconnect()
        bleClient = nil
        connectionState = .disconnected
    }

    func refreshWatchInfo() {
        guard !Store.isSimulated else { return }
        ensureConnected { [weak self] client in
            guard let self else { return }
            let queries: [UInt64] = [3, 9, 5, 4, 15, 7, 8, 26, 53, 28, 22, 18, 45, 13, 17, 50, 51]
            var idx = 0

            @MainActor func next() {
                self.refreshWatchdog?.cancel()
                if idx >= queries.count {
                    self.activeFrameHandler = nil
                    Task { self.syncHealth() }
                    self.connectionState = .connected
                    self.store.log.post(.info, "Watch info refreshed", source: "BLE")
                    return
                }
                client.send(.getRequest(targetMsgId: queries[idx]))
                idx += 1
                // The watch leaves some questions unanswered.
                self.refreshWatchdog = Task {
                    try? await Task.sleep(for: .seconds(2))
                    if !Task.isCancelled { next() }
                }
            }

            self.activeFrameHandler = { [weak self] channel, frame in
                guard let self, channel == "8801", idx > 0, UInt64(frame.msgId) == queries[idx - 1] else { return }
                switch frame.msgId {
                case 3:  self.watchInfo = WatchInfo(protobuf: frame.payload)
                case 4:  self.userProfile = UserProfile(protobuf: frame.payload)
                case 5:  self.watchTime = WatchTime(protobuf: frame.payload)
                case 7:  self.screenBrightness = ScreenBrightness(protobuf: frame.payload)
                case 8:  self.screenTimeout = ScreenTimeout(protobuf: frame.payload)
                case 9:  self.batteryInfo = BatteryInfo(protobuf: frame.payload)
                case 15: self.dailyGoals = DailyGoals(protobuf: frame.payload)
                case 26: self.hrAlert = HeartRateAlert(protobuf: frame.payload)
                case 53: self.vibration = VibrationStrength(protobuf: frame.payload)
                default: break
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { next() }
            }
            next()
        }
    }

    func applyWatchSettings() {
        let frames: [EAFrame] = [
            screenBrightness.encodeFrame(),
            screenTimeout.encodeFrame(),
            hrAlert.encodeFrame(),
            vibration.encodeFrame(),
        ] + (raiseToWake.map { [$0.encodeFrame()] } ?? [])
        if Store.isSimulated {
            statusBanner = String(localized: "Watch settings updated.")
            return
        }
        ensureConnected { [weak self] client in
            guard let self else { return }
            for (i, frame) in frames.enumerated() {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.08) {
                    client.send(frame)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(frames.count) * 0.08 + 0.1) {
                self.statusBanner = String(localized: "Watch settings applied.")
                self.store.log.post(.info, "Applied brightness=\(self.screenBrightness.level)%, timeout=\(self.screenTimeout.seconds)s, vibration=\(self.vibration)", source: "BLE")
            }
        }
    }

    func syncMacTime() {
        guard !Store.isSimulated else {
            watchTime = WatchTime(date: Date())
            statusBanner = String(localized: "Time synced.")
            return
        }
        let now = WatchTime(date: Date())
        ensureConnected { [weak self] client in
            guard let self else { return }
            self.activeFrameHandler = { [weak self] channel, _ in
                guard let self, channel == "8801" else { return }
                self.activeFrameHandler = nil
                self.watchTime = now
                self.statusBanner = String(localized: "Watch time synced to Mac.")
                self.store.log.post(.info, "Synced time \(now.formatted)", source: "BLE")
            }
            client.send(now.encodeFrame())
        }
    }

    func importDialWithPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "bin") ?? .data]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        importDial(from: url)
    }

    func importDial(from url: URL) {
        do {
            let data = try Data(contentsOf: url)
            let inspected = try DialBinary.inspect(data)
            importedDial = inspected
            importedDialName = url.deletingPathExtension().lastPathComponent
            statusBanner = String(localized: "Imported \"\(url.lastPathComponent)\" (\(inspected.layerTypes.count) layers, \(inspected.totalBytes / 1024) KB).")
            store.log.post(.info, "Imported \(url.lastPathComponent) (\(inspected.totalBytes) bytes, \(inspected.layerTypes.count) layers)", source: "Dial")
        } catch {
            statusBanner = error.localizedDescription
            store.log.post(.error, "Import failed: \(error.localizedDescription)", source: "Dial")
        }
    }

    func pushDial(_ doc: DialDocument) {
        let gen = doc.compile()
        pushRawDial(name: doc.name, data: gen.binary)
    }

    func pushRawDial(name: String, data: Data) {
        guard let upload = DialUploadRequest(dialFileData: data) else {
            statusBanner = String(localized: "Watchface exceeds the 512 KB flash limit.")
            return
        }
        let total = upload.payload.count
        let blockSize = Int(upload.waitBytes)
        uploadProgress = UploadProgress(dialName: name, sentBytes: 0, totalBytes: total, statusText: String(localized: "Connecting…"))
        statusBanner = nil

        if Store.isSimulated {
            uploadProgress = nil
            statusBanner = String(localized: "Simulated push of \"\(name)\" complete.")
            return
        }

        ensureConnected { [weak self] client in
            guard let self else { return }

            func sendBlock(from offset: Int) {
                guard offset < total else { return }
                let blockEnd = min(offset + blockSize, total)
                let chunkLen = client.maxWriteLength
                var pos = offset
                var step = 0
                while pos < blockEnd {
                    let end = min(pos + chunkLen, blockEnd)
                    let slice = upload.payload.subdata(in: pos..<end)
                    let delay = Double(step) * 0.012
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                        client.writeRaw9902(slice)
                    }
                    pos = end
                    step += 1
                }
            }

            self.activeFrameHandler = { [weak self] channel, frame in
                guard let self, channel == "9901", frame.msgId == 9000 else { return }
                let resp = OTAResponse(protobuf: frame.payload)
                switch resp.status {
                case 0:
                    self.uploadProgress?.statusText = String(localized: "Uploading…")
                    sendBlock(from: 0)
                case 3:
                    self.uploadProgress?.sentBytes = resp.receivedBytes
                    self.uploadProgress?.statusText = String(localized: "Uploading…")
                    if resp.receivedBytes < total {
                        sendBlock(from: resp.receivedBytes)
                    }
                case 5:
                    self.uploadProgress?.sentBytes = total
                    self.uploadProgress?.statusText = String(localized: "Applying on watch…")
                    self.activeFrameHandler = nil
                    self.store.log.post(.info, "Pushed \(name) (\(total) bytes, crc=0x\(String(format: "%04X", upload.crc16)))", source: "Dial")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        self.uploadProgress = nil
                        self.statusBanner = String(localized: "\"\(name)\" uploaded to watch.")
                    }
                default:
                    self.activeFrameHandler = nil
                    self.uploadProgress = nil
                    self.statusBanner = String(localized: "Upload failed (status \(resp.status)).")
                }
            }

            self.uploadProgress?.statusText = String(localized: "Starting upload…")
            client.send(upload.encodeStartFrame(), channel: "9901")
        }
    }
}
