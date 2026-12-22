import ApexWatchKit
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
            // The health pages again over a week.
            await run.shootPages(SidebarItem.healthPages.dropFirst().dropLast().map { "\($0.rawValue)-week" }) { name in
                model.health.range = .week
                if let page = pages.first(where: { name == "\($0.rawValue)-week" }) { model.sidebar = page }
            }
            model.health.range = .day
            await run.shoot("watch-alarm", in: "states", window: { WindowShot.mainWindow()?.attachedSheet }, show: {
                model.sidebar = .watch
                model.editingAlarm = AlarmDraft(alarm: model.alarms?.first ?? Alarm(), isNew: false)
            }, hide: { model.editingAlarm = nil })
            await run.shootSettings(
                tabs: SettingsTab.allCases.map(\.rawValue),
                open: { openSettings() },
                select: { tab in if let t = SettingsTab(rawValue: tab) { model.settingsTab = t } }
            )
            run.finish()
        }
    }
}
