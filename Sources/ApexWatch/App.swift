import ApexWatchKit
import AppKit
import AppShellUpdates
import AppTestKit
import LogKit
import SwiftUI

@main
struct ApexWatchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel(store: Store.makeStore())

    var body: some Scene {
        Window("Apex Watch", id: "main") {
            ContentView()
                .environment(model)
                .themed()
                .overlay { if GridOverlay.enabled { GridOverlay() } }
                .frame(minWidth: 920, minHeight: 580)
        }
        .defaultSize(width: 1080, height: 740)
        .windowToolbarStyle(.unified)
        .commands {
            SidebarCommands()
            ToolbarCommands()
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") { AppUpdater.shared.checkForUpdates() }
                    .disabled(!AppUpdater.shared.isAvailable)
            }
            CommandMenu("Navigate") {
                ForEach(Array(SidebarItem.allCases.enumerated()), id: \.element.id) { index, page in
                    Button(page.title) { model.sidebar = page }
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
                }
            }
        }

        Settings {
            SettingsView()
                .environment(model)
                .themed()
        }
        .windowResizability(.contentSize)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--selftest") {
            SelfTest.run()
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        _ = AppUpdater.shared
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

enum Store {
    static var isOverridden: Bool { TestRun.isTestRun() }

    static var folder: URL {
        let dir = URL.applicationSupportDirectory.appending(path: "ApexWatch", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var url: URL { TestRun.store() ?? folder.appending(path: "store.json") }

    static func makeStore() -> WatchStore {
        let logURL: URL
        if isOverridden {
            logURL = url.deletingPathExtension().appendingPathExtension("log")
        } else {
            logURL = LogStore.defaultFileURL(app: "ApexWatch")
        }
        let log = LogStore(fileURL: logURL)
        return WatchStore(fileURL: url, log: log)
    }
}
