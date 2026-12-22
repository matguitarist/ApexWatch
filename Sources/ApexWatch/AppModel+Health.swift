import ApexWatchKit
import Foundation

/// Health over Bluetooth: the upload of records, readings on demand, and what the watch monitors.
extension AppModel {
    /// Asks the watch for everything it recorded since the last sync.
    func syncHealth() {
        guard !Store.isSimulated, !health.isSyncing, health.checking == nil, uploadProgress == nil else { return }
        ensureConnected { [weak self] client in
            guard let self, !self.health.isSyncing else { return }
            self.health.beginUpload()
            self.healthUpload = HealthUpload()
            self.healthTimeouts = 0
            // The watch files records by its own clock, so set it first.
            client.send(WatchTime(date: Date()).encodeFrame())
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                client.send(.getRequest(targetMsgId: 40))
                try? await Task.sleep(for: .milliseconds(400))
                self.requestNextHealthType(client)
            }
        }
    }

    private func requestNextHealthType(_ client: ApexBLEClient) {
        guard health.isSyncing else { return }
        guard let request = healthUpload.nextRequest() else {
            healthWatchdog?.cancel()
            health.endUpload()
            return
        }
        health.sync = .running(healthUpload.fraction)
        client.send(request)
        watchHealth(client)
    }

    /// Moves on when a type gets no answer, and gives up after two in a row.
    private func watchHealth(_ client: ApexBLEClient) {
        healthWatchdog?.cancel()
        healthWatchdog = Task { [weak self] in
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled, let self, self.health.isSyncing else { return }
            self.healthTimeouts += 1
            if self.healthTimeouts >= 2 {
                self.stopHealth(String(localized: "The watch stopped answering. Wake it and sync again."))
            } else {
                self.requestNextHealthType(client)
            }
        }
    }

    /// Ends whatever health work runs, keeping the records received so far.
    func stopHealth(_ reason: String) {
        healthWatchdog?.cancel()
        health.endUpload(error: reason)
        if health.checking != nil {
            health.checking = nil
            health.message = reason
        }
    }

    /// Sees every frame, before the page that waits for an answer.
    func receiveHealth(channel: String, frame: EAFrame, client: ApexBLEClient) {
        switch (channel, frame.msgId) {
        case ("8803", _):
            do {
                try health.receive(frame)
                client.send(HealthHistory.acknowledgement(for: frame), channel: "8803")
                healthTimeouts = 0
                if health.isSyncing { watchHealth(client) }
            } catch {
                // Not saved, so not acknowledged: the watch keeps it for the next sync.
                stopHealth(String(localized: "Health data could not be saved: \(error.localizedDescription)"))
            }
        case ("8802", 2001) where HealthUpload.isFinished(frame) && health.isSyncing:
            healthTimeouts = 0
            requestNextHealthType(client)
        case ("8802", 2009):
            guard let check = health.checking, let result = check.result(frame) else { return }
            finish(check, result)
        case ("8801", 40):
            // Around midnight the total may belong to either day.
            let now = Date(), sinceMidnight = now.timeIntervalSince(Calendar.current.startOfDay(for: now))
            if sinceMidnight > 120, sinceMidnight < 86_280 {
                health.receive(DayTotal(day: HealthAnalytics.dayKey(now), protobuf: frame.payload))
            }
        case ("8801", 15):
            let goals = DailyGoals(protobuf: frame.payload)
            if goals.steps > 0 { health.setGoals(goals) }
        case ("8801", 17), ("8801", 50), ("8801", 51):
            var monitoring = health.monitoring ?? HealthMonitoring()
            monitoring.read(frame)
            health.monitoring = monitoring
        case ("8801", _):
            receiveRoutine(frame)
        default:
            break
        }
    }

    // MARK: Readings on demand

    func startCheck(_ check: SpotCheck) {
        guard !Store.isSimulated, !isBusy else { return }
        ensureConnected { [weak self] client in
            guard let self else { return }
            self.health.checking = check
            self.health.message = nil
            client.send(check.startFrame)
            self.healthWatchdog?.cancel()
            self.healthWatchdog = Task { [weak self] in
                try? await Task.sleep(for: .seconds(75))
                guard !Task.isCancelled, let self, self.health.checking == check else { return }
                self.finish(check, .failed)
            }
        }
    }

    private func finish(_ check: SpotCheck, _ result: SpotCheck.Result) {
        switch result {
        case .started: return
        case .value(let value): health.add(check, value: value)
        case .failed: health.message = String(localized: "The watch got no reading. Wear it snug on your wrist, keep still, and try again.")
        }
        healthWatchdog?.cancel()
        health.checking = nil
        // After a measurement the watch ignores commands until the next connection.
        disconnectWatch()
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            self?.ensureConnected { _ in }
        }
    }

    // MARK: Settings on the watch

    func applyMonitoring(_ monitoring: HealthMonitoring) {
        if Store.isSimulated { health.monitoring = monitoring }
        send(monitoring.encodeFrames(), thenRead: [17, 50, 51], done: String(localized: "Health monitoring updated on the watch."))
    }

    func applyGoals(_ goals: DailyGoals) {
        if Store.isSimulated {
            dailyGoals = goals
            health.setGoals(goals)
        }
        send([goals.encodeFrame()], thenRead: [15], done: String(localized: "Daily goals updated on the watch."))
    }

    func findWatch(_ on: Bool) {
        send([FindWatch.frame(on: on)], thenRead: [], done: nil)
        isFindingWatch = on
    }

    /// Writes settings one at a time, then reads them back so the page shows what the watch kept.
    func send(_ frames: [EAFrame], thenRead ids: [UInt64], done: String?) {
        guard !Store.isSimulated else {
            if let done { statusBanner = done }
            return
        }
        ensureConnected { [weak self] client in
            Task {
                for frame in frames + ids.map({ EAFrame.getRequest(targetMsgId: $0) }) {
                    client.send(frame)
                    try? await Task.sleep(for: .milliseconds(250))
                }
                if let done { self?.statusBanner = done }
            }
        }
    }
}
