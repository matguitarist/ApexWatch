import ApexWatchKit
import AppKit
import LogKit
import Observation
import UniformTypeIdentifiers

/// The health records on this Mac, and what the health pages show of them. BLE work is in AppModel+Health.
@Observable
final class HealthModel {
    enum Sync: Equatable {
        case idle
        case running(Double)
        case failed(String)
    }

    let store: HealthStore
    private let log: LogStore

    private(set) var health: HealthAnalytics { didSet { bests = [:] } }
    /// Finding a best day reads every day, so it is done once per change of the data.
    @ObservationIgnored private var bests: [HealthMetric: BestDay?] = [:]
    private(set) var lastSync: Date?
    var sync: Sync = .idle
    /// What the watch measures by itself; nil until it has been read.
    var monitoring: HealthMonitoring?
    var checking: SpotCheck?
    var message: String?

    // The day and span every health page shows.
    var date = Date()
    var range: HealthRange = .day

    /// Records of a running upload; pages change once, when it ends.
    private var incoming: HealthDatabase?

    var database: HealthDatabase { health.database }
    var isSyncing: Bool { if case .running = sync { true } else { false } }

    init(store: HealthStore, log: LogStore) {
        self.store = store
        self.log = log
        health = HealthAnalytics(store.load())
        if !Store.isOverridden { lastSync = UserDefaults.standard.object(forKey: "ApexWatch.lastHealthSync") as? Date }
    }

    func best(_ metric: HealthMetric) -> BestDay? {
        let health = health
        if let known = bests[metric] { return known }
        let best = health.best(metric)
        bests[metric] = .some(best)
        return best
    }

    func show(_ database: HealthDatabase, syncedAt date: Date) {
        health = HealthAnalytics(database)
        lastSync = date
    }

    // MARK: Upload

    func beginUpload() {
        incoming = database
        sync = .running(0)
        message = nil
    }

    /// Puts the frame on disk. Only then may the watch be told to forget it.
    func receive(_ frame: EAFrame) throws {
        guard let history = HealthHistory(frame) else { return }
        try store.record(frame)
        var database = incoming ?? self.database
        database.merge(history)
        if incoming != nil { incoming = database } else { save(database) }
    }

    func receive(_ total: DayTotal) {
        var database = incoming ?? self.database
        database.merge(total)
        if incoming != nil { incoming = database } else { save(database) }
    }

    func endUpload(error: String? = nil) {
        guard let incoming else { return }
        self.incoming = nil
        save(incoming)
        if let error {
            sync = .failed(error)
            log.post(.warning, "Health sync stopped: \(error)", source: "Health")
        } else {
            sync = .idle
            lastSync = Date()
            if !Store.isOverridden { UserDefaults.standard.set(lastSync, forKey: "ApexWatch.lastHealthSync") }
            log.post(.info, "Health sync finished", source: "Health")
        }
    }

    func setGoals(_ goals: DailyGoals) {
        guard goals != database.goals else { return }
        incoming?.goals = goals
        var database = database
        database.goals = goals
        save(database)
    }

    func add(_ check: SpotCheck, value: Int) {
        let reading = [Reading(t: Int(Date().timeIntervalSince1970), v: value)]
        var database = database
        switch check {
        case .heartRate: database.merge(.heartRate(reading))
        case .oxygen: database.merge(.oxygen(reading))
        case .stress: database.merge(.stress(reading))
        }
        save(database)
    }

    private func save(_ database: HealthDatabase) {
        health = HealthAnalytics(database)
        do {
            try store.save(database)
        } catch {
            message = error.localizedDescription
            log.post(.error, "Could not save health data: \(error.localizedDescription)", source: "Health")
        }
    }

    // MARK: Files

    func exportData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(database)
    }

    /// Adds the records of an export to this Mac's. Nothing is replaced or removed.
    func importData(_ data: Data) throws {
        var database = database
        database.merge(try JSONDecoder().decode(HealthDatabase.self, from: data))
        save(database)
    }

    func exportWithPanel(spreadsheet: Bool) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [spreadsheet ? .commaSeparatedText : .json]
        panel.nameFieldStringValue = "ApexWatch Health \(HealthAnalytics.dayKey(Date()))"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = spreadsheet ? Data(database.csv().utf8) : try exportData()
            try data.write(to: url, options: .atomic)
            message = String(localized: "Exported \(url.lastPathComponent).")
        } catch {
            message = error.localizedDescription
        }
    }

    func importWithPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try importData(Data(contentsOf: url))
            message = String(localized: "Added the health data from \(url.lastPathComponent).")
        } catch {
            message = String(localized: "\(url.lastPathComponent) isn't an ApexWatch health export.")
        }
    }

    // MARK: Dates

    var canGoForward: Bool { health.interval(range, containing: date).end <= Date() }

    func step(_ direction: Int) {
        guard direction < 0 || canGoForward else { return }
        let days = switch range {
        case .day: 1
        case .week: 7
        case .month: 30
        case .year: 365
        }
        date = min(Date(), Calendar.current.date(byAdding: .day, value: direction * days, to: date) ?? date)
    }
}
