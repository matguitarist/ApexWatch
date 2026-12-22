import AppShellUpdates
import LogKitUI
import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        @Bindable var model = model
        NavigationSplitView {
            List(selection: $model.sidebar) {
                Section("Health") { rows(SidebarItem.healthPages) }
                Section("Watch") { rows(SidebarItem.watchPages) }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 240)
            .listStyle(.sidebar)
        } detail: {
            detailPage
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .gridArea("detail")
        }
        .noInitialFocus()
        .task {
            Snapshot.runIfRequested(model: model, openSettings: openSettings)
        }
    }

    private func rows(_ pages: [SidebarItem]) -> some View {
        ForEach(pages) { page in
            Label(page.title, systemImage: page.symbol).tag(page)
        }
    }

    @ViewBuilder
    private var detailPage: some View {
        switch model.sidebar {
        case .summary:  SummaryPage()
        case .activity: MetricPage(page: .activity, metrics: [.steps, .energy, .distance, .activeTime])
        case .heart:    MetricPage(page: .heart, metrics: [.heartRate, .restingHeartRate])
        case .sleep:    SleepPage()
        case .vitals:   MetricPage(page: .vitals, metrics: [.oxygen, .stress])
        case .workouts: WorkoutsPage()
        case .watch:
            WatchPage()
        case .gallery:
            GalleryPage()
        case .designer:
            DesignerPage()
        case .log:
            LogViewer(model: model.logModel)
                .navigationTitle(String(localized: "Activity Log"))
                .toolbar {
                    ToolbarItem(placement: .automatic) {
                        @Bindable var model = model
                        Toggle(String(localized: "BLE Packets"), isOn: $model.packetMonitorEnabled)
                            .toggleStyle(.switch)
                            .help(String(localized: "Log raw 0x8800 and 0x9900 BLE frames and decoded Protobuf fields"))
                    }
                }
        }
    }
}
