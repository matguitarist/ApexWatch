import AppShellUpdates
import LogKitUI
import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        @Bindable var model = model
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $model.sidebar) { item in
                Label(item.title, systemImage: item.symbol)
                    .tag(item)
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

    @ViewBuilder
    private var detailPage: some View {
        switch model.sidebar {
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
