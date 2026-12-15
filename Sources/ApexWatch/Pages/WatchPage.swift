import ApexWatchKit
import SwiftUI

struct WatchPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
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

                        Card {
                            HStack {
                                Label(String(localized: "Display & Alerts"), systemImage: "sun.max")
                                    .font(.headline)
                                Spacer()
                                Button(String(localized: "Apply")) {
                                    model.applyWatchSettings()
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                                .disabled(model.isBusy)
                            }
                            HStack {
                                Text(String(localized: "Brightness"))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Slider(
                                    value: Binding(
                                        get: { Double(model.screenBrightness.level) },
                                        set: { model.screenBrightness.level = Int($0) }
                                    ),
                                    in: 10...100,
                                    step: 5
                                )
                                .frame(width: 112)
                                Text("\(model.screenBrightness.level)%")
                                    .font(.callout.monospacedDigit())
                                    .frame(width: 40, alignment: .trailing)
                            }
                            Picker(String(localized: "Screen Timeout"), selection: $model.screenTimeout.seconds) {
                                Text(String(localized: "5 s")).tag(5)
                                Text(String(localized: "10 s")).tag(10)
                                Text(String(localized: "15 s")).tag(15)
                                Text(String(localized: "20 s")).tag(20)
                                Text(String(localized: "30 s")).tag(30)
                            }
                            Picker(String(localized: "Active Dial Slot"), selection: $model.dialSlot.index) {
                                ForEach(1...6, id: \.self) { slot in
                                    Text(String(localized: "Slot \(slot)")).tag(slot)
                                }
                            }
                            Toggle(String(localized: "HR Alert (\(model.hrAlert.minBpm)–\(model.hrAlert.maxBpm) BPM)"), isOn: $model.hrAlert.enabled)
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
