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
        t.check("all 12 built-in presets compile under 512 KB", dials.count == 12 && dials.allSatisfy { $0.binary.count <= DialBinary.maxFlashBytes })

        t.finish()
    }
}
