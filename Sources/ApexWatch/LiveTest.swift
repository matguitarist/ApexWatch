import ApexWatchKit
import Foundation

/// Runs the app's own sync against the real watch, on a /tmp store:
///   APP_STORE=/tmp/ApexWatch-live.json APP_LIVE=1 ApexWatch --livetest
/// The watch forgets what it uploads, so keep the store's journal and archive if records arrived.
enum LiveTest {
    static func run() {
        guard Store.isOverridden, !Store.isSimulated else {
            print("LIVE refused: set APP_STORE in /tmp and APP_LIVE=1")
            exit(2)
        }
        Task {
            let model = AppModel(store: Store.makeStore())
            model.refreshWatchInfo()
            // The refresh ends by starting the health sync.
            guard await wait(40, until: { model.health.isSyncing }) else { return finish("no connection: \(model.connectionState)", false) }
            print("LIVE watch \(model.watchInfo?.firmwareVersion ?? "?"), monitoring \(String(describing: model.health.monitoring))")
            guard await wait(90, until: { !model.health.isSyncing }) else { return finish("the sync never ended", false) }
            let data = model.health.database
            print("LIVE totals \(data.totals), activity \(data.activity.count), heart \(data.heartRate.count), sleep \(data.sleep.count), workouts \(data.workouts.count)")
            guard model.health.sync == .idle else { return finish("sync ended as \(model.health.sync)", false) }

            // Change monitoring, read it back, and put the watch as it was.
            guard let before = model.health.monitoring else { return finish("monitoring was not read", false) }
            let trial = HealthMonitoring(heartRateMinutes: before.heartRateMinutes == 30 ? 10 : 30, sleepOxygen: true, stress: true)
            model.applyMonitoring(trial)
            let written = await wait(8, until: { model.health.monitoring == trial })
            print("LIVE monitoring reads back \(String(describing: model.health.monitoring))")
            model.applyMonitoring(before)
            try? await Task.sleep(for: .seconds(3))
            let restored = model.health.monitoring == before
            model.disconnectWatch()
            finish("monitoring written \(written), restored \(restored)", written && restored)
        }
    }

    private static func wait(_ seconds: Int, until done: () -> Bool) async -> Bool {
        for _ in 0..<seconds * 5 {
            if done() { return true }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return done()
    }

    private static func finish(_ text: String, _ passed: Bool) {
        print("LIVE \(passed ? "PASS" : "FAIL") \(text)")
        exit(passed ? 0 : 1)
    }
}
