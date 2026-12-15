import ApexWatchKit
import SwiftUI

struct WatchPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                PageHeader(
                    symbol: "applewatch",
                    title: String(localized: "Apex Fit PLUS"),
                    summary: connectionSummary
                ) {
                    Button(String(localized: "Connect & Refresh")) {
                        model.refreshWatchInfo()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.isBusy)

                    Button(String(localized: "Sync Time")) {
                        model.syncMacTime()
                    }
                    .buttonStyle(.bordered)
                    .disabled(model.isBusy)

                    if model.connectionState == .connected {
                        Button(String(localized: "Disconnect")) {
                            model.disconnectWatch()
                        }
                        .buttonStyle(.bordered)
                        .disabled(model.isBusy)
                    }
                }

                if let banner = model.statusBanner {
                    HStack(spacing: Space.sm) {
                        Image(systemName: "info.circle")
                            .foregroundStyle(Palette.accentText)
                        Text(banner)
                            .font(.callout)
                        Spacer()
                    }
                    .padding(Space.md)
                    .cardBackground(Radius.banner)
                }

                if let info = model.watchInfo {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: Space.lg)], spacing: Space.lg) {
                        Card {
                            Label(String(localized: "Device"), systemImage: "cpu")
                                .font(.headline)
                            infoRow(String(localized: "Model"), info.watchType)
                            infoRow(String(localized: "Firmware"), info.firmwareVersion)
                            infoRow(String(localized: "Serial"), info.watchId)
                            infoRow(String(localized: "BLE MAC"), info.bleMac)
                            infoRow(String(localized: "Display"), "\(info.lcdWidth) × \(info.lcdHeight) (\(info.maxWatchSizeKB) KB max)")
                        }

                        Card {
                            Label(String(localized: "Battery & Clock"), systemImage: "battery.75percent")
                                .font(.headline)
                            if let b = model.batteryInfo {
                                infoRow(String(localized: "Battery"), "\(b.level)%\(b.charging ? " (Charging)" : "")")
                            }
                            if let t = model.watchTime {
                                infoRow(String(localized: "Watch Time"), t.formatted)
                            }
                            if let p = model.userProfile {
                                let kg = String(format: "%.1f kg", Double(p.weightGrams) / 1000.0)
                                infoRow(String(localized: "Profile"), "\(p.age) yrs · \(p.heightCm) cm · \(kg)")
                            }
                        }

                        if let g = model.dailyGoals {
                            Card {
                                Label(String(localized: "Daily Goals"), systemImage: "flame")
                                    .font(.headline)
                                infoRow(String(localized: "Steps"), "\(g.steps)")
                                infoRow(String(localized: "Calories"), "\(g.calories / 1000) kcal")
                                infoRow(String(localized: "Distance"), "\(g.distanceMeters / 1000) km")
                                infoRow(String(localized: "Sport"), "\(g.sportSeconds / 60) min")
                                infoRow(String(localized: "Sleep"), "\(g.sleepSeconds / 3600) h")
                            }
                        }
                    }
                    .gridProbe("watch-cards", area: "detail")
                } else {
                    ContentUnavailableView(
                        String(localized: "Watch Disconnected"),
                        systemImage: "applewatch.slash",
                        description: Text("Turn off Bluetooth on your phone, wake the watch screen, and click Connect & Refresh.")
                    )
                    .frame(maxWidth: .infinity, minHeight: 280)
                    .cardBackground()
                }
            }
            .padding(Space.margin)
        }
        .navigationTitle(String(localized: "Watch"))
    }

    private var connectionSummary: String {
        switch model.connectionState {
        case .disconnected:
            return String(localized: "Connect over Bluetooth LE to inspect your watch, sync time, and push watchfaces.")
        case .connecting:
            return String(localized: "Scanning and connecting to Apex Fit PLUS…")
        case .connected:
            return String(localized: "Connected to Apex Fit PLUS over BLE (0x8800 / 0x9900).")
        case .error(let msg):
            return msg
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.body.monospacedDigit())
                .textSelection(.enabled)
        }
        .font(.callout)
    }
}
