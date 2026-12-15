import AppKit
import AppTestKit
import SwiftUI

enum Snapshot {
    static func runIfRequested(model: AppModel, openSettings: OpenSettingsAction) {
        guard let run = SnapshotRun.requested(layoutData: { GridProbes.shared.layoutData(window: $0) }) else { return }
        Task {
            await run.start()
            let pages = SidebarItem.allCases
            await run.shootPages(pages.map(\.rawValue)) { name in
                if let page = pages.first(where: { $0.rawValue == name }) {
                    model.sidebar = page
                }
            }
            await run.shootSettings(
                tabs: SettingsTab.allCases.map(\.rawValue),
                open: { openSettings() },
                select: { tab in if let t = SettingsTab(rawValue: tab) { model.settingsTab = t } }
            )
            run.finish()
        }
    }
}
