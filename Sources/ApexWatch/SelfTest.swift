import ApexWatchKit
import AppTestKit
import Foundation
import LogKit

enum SelfTest {
    static func run() {
        let t = AppTestKit.SelfTest()
        let store = Store.makeStore()

        store.log.post(.info, "Running ApexWatch self-test", source: "SelfTest")
        let logExists = store.log.fileURL.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
        t.check("log store writes entries", logExists)

        var doc = DialDocument.presets[0]
        doc.name = "SelfTest Meridian"
        do {
            try store.save(WatchStoreData(customDials: [doc]))
            let loaded = store.load()
            t.check("store saves and reloads custom dials", loaded.customDials.first?.name == "SelfTest Meridian")
        } catch {
            t.check("store saves and reloads custom dials", false)
        }

        let dials = AppleDials.buildAll()
        t.check("every built-in face compiles under 512 KB", dials.count == DialStyle.allCases.count && dials.allSatisfy { $0.binary.count <= DialBinary.maxFlashBytes })

        // Health: a frame is on disk before the upload ends, an import adds without replacing, goals survive.
        let healthStore = Store.makeHealthStore()
        let health = HealthModel(store: healthStore, log: store.log)
        t.check("health data starts empty", health.database.isEmpty)
        health.beginUpload()
        do {
            try health.receive(EAFrame(msgId: 3003, payload: Data(hex: "0801120808a89caed8061048") ?? Data()))
            t.check("a health frame is saved before it is acknowledged", HealthStore.frames(in: healthStore.journalURL).count == 1)
            t.check("health pages wait for the end of the upload", health.database.isEmpty)
            health.endUpload(error: "test")
            t.check("an interrupted upload keeps its records", health.database.heartRate == [Reading(t: 1_795_919_400, v: 72)])

            var phone = HealthDatabase()
            phone.merge(.heartRate([Reading(t: 1_795_919_500, v: 80)]))
            try health.importData(JSONEncoder().encode(phone))
            t.check("importing adds to the records", healthStore.load().heartRate.map(\.v) == [72, 80])
            t.check("a file that isn't an export is refused", (try? health.importData(Data("[]".utf8))) == nil)
        } catch {
            t.check("health data saves: \(error.localizedDescription)", false)
        }
        let seeded = HealthAnalytics(SeedData.health(goals: nil))
        t.check("sample data fills every page", HealthMetric.allCases.allSatisfy { !seeded.buckets($0, .month, containing: Date()).isEmpty })
        t.check("sample data has a sleep score and usual ranges", seeded.sleepScore(on: Date()) != nil && seeded.vitals(on: Date()).contains { $0.range != nil })
        let model = AppModel(store: store)
        model.seedSampleData()
        let before = model.alarms?.count ?? 0
        model.save(Alarm(id: 9, hour: 5), isNew: true)
        t.check("a new alarm is listed first and dated", model.alarms?.count == before + 1 && model.alarms?.first?.date != nil)
        if let first = model.alarms?.first { model.delete(first) }
        t.check("a deleted alarm is gone", model.alarms?.count == before)
        t.check("page shortcuts fit the number keys", SidebarItem.allCases.count <= 10)

        t.finish()
    }
}
