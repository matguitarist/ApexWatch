import ApexWatchKit
import SwiftUI

struct DesignerPage: View {
    @Environment(AppModel.self) private var model

    private static let accentSwatches: [ApexWatchKit.RGBColor] = [
        .iceBlue, .ultraOrange, .coralRed, .mintGreen, .pureWhite,
    ]

    var body: some View {
        @Bindable var model = model
        HSplitView {
            // Left: Live 240x280 Watch Canvas + Flash Budget
            VStack(spacing: Space.lg) {
                Spacer(minLength: 0)

                ZStack {
                    RoundedRectangle(cornerRadius: Radius.card * 2, style: .continuous)
                        .fill(.background.secondary)
                        .frame(width: 268, height: 308)
                        .overlay(
                            RoundedRectangle(cornerRadius: Radius.card * 2, style: .continuous)
                                .strokeBorder(.separator, lineWidth: 2)
                        )

                    if let img = model.designerPreviewImage {
                        Image(nsImage: img)
                            .resizable()
                            .frame(width: 240, height: 280)
                            .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                    }
                }

                // Flash budget meter
                VStack(alignment: .leading, spacing: Space.xs) {
                    let kb = Double(model.compiledSizeBytes) / 1024.0
                    let fraction = min(1.0, Double(model.compiledSizeBytes) / Double(DialBinary.maxFlashBytes))
                    HStack {
                        Text(String(localized: "Flash Budget"))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(String(format: "%.1f / 512 KB", kb))
                            .font(.callout.monospacedDigit())
                    }
                    ProgressView(value: fraction)
                }
                .frame(width: 268)
                .padding(Space.md)
                .cardBackground(Radius.banner)

                HStack(spacing: Space.sm) {
                    Button(String(localized: "Save")) {
                        model.saveActiveDocument()
                    }
                    .buttonStyle(.bordered)

                    Button(String(localized: "Export .bin")) {
                        model.exportActiveDialWithPanel()
                    }
                    .buttonStyle(.bordered)

                    Button(String(localized: "Push to Watch")) {
                        model.pushDial(model.activeDocument)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.isBusy)
                }

                Spacer(minLength: 0)
            }
            .padding(Space.margin)
            .frame(minWidth: 340, maxWidth: .infinity, maxHeight: .infinity)

            // Right: Native macOS Form Inspector
            Form {
                Section(String(localized: "Watchface")) {
                    TextField(String(localized: "Name"), text: $model.activeDocument.name)
                    Picker(String(localized: "Base Style"), selection: $model.activeDocument.style) {
                        ForEach(DialStyle.allCases) { style in
                            Text(style.displayName).tag(style)
                        }
                    }
                    if model.activeDocument.style.isAnalog {
                        Picker(String(localized: "Hands"), selection: $model.activeDocument.handStyle) {
                            Text(String(localized: "Hollow")).tag(HandStyle.hollow)
                            Text(String(localized: "Solid")).tag(HandStyle.solid)
                        }
                    }
                    LabeledContent(String(localized: "Dial Accent")) {
                        HStack(spacing: Space.sm) {
                            ForEach(Self.accentSwatches, id: \.self) { swatch in
                                Button {
                                    model.activeDocument.accent = swatch
                                } label: {
                                    Circle()
                                        .fill(Color(red: swatch.r, green: swatch.g, blue: swatch.b))
                                        .frame(width: 20, height: 20)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(.primary, lineWidth: model.activeDocument.accent == swatch ? 2 : 0)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                            ColorPicker(
                                String(localized: "Custom Accent"),
                                selection: rgbBinding(\.accent),
                                supportsOpacity: false
                            )
                            .labelsHidden()
                        }
                    }
                    LabeledContent(String(localized: "Digit Color")) {
                        HStack(spacing: Space.sm) {
                            ColorPicker(
                                String(localized: "Digit Color"),
                                selection: rgbBinding(\.digitColor),
                                supportsOpacity: false
                            )
                            .labelsHidden()
                            if model.activeDocument.digitColor != .pureWhite {
                                Button(String(localized: "Reset")) {
                                    model.activeDocument.digitColor = .pureWhite
                                }
                                .buttonStyle(.borderless)
                                .controlSize(.small)
                            }
                        }
                    }
                }

                Section(String(localized: "Background")) {
                    HStack {
                        Button(String(localized: "Choose Photo…")) {
                            model.pickBackgroundPhoto()
                        }
                        if model.activeDocument.backgroundImageData != nil {
                            Button(String(localized: "Clear"), role: .destructive) {
                                model.activeDocument.backgroundImageData = nil
                            }
                        }
                    }
                    if model.activeDocument.backgroundImageData != nil {
                        LabeledContent(String(localized: "Dimming")) {
                            Slider(value: $model.activeDocument.backgroundDim, in: 0.0...0.85)
                                .frame(width: 140)
                        }
                    }
                }

                Section(String(localized: "Complications")) {
                    Toggle(String(localized: "Battery Icon"), isOn: $model.activeDocument.showBattery)
                    Toggle(String(localized: "Weekday"), isOn: $model.activeDocument.showWeekday)
                    Toggle(String(localized: "Date"), isOn: $model.activeDocument.showDate)
                    if model.activeDocument.style != .california && model.activeDocument.style != .numeralsDuo && model.activeDocument.style != .minimalist {
                        Toggle(String(localized: "Heart Rate (BPM)"), isOn: $model.activeDocument.showHeartRate)
                        Toggle(String(localized: "Steps"), isOn: $model.activeDocument.showSteps)
                        Toggle(String(localized: "Calories (KCAL)"), isOn: $model.activeDocument.showCalories)
                    }
                }

                Section(String(localized: "Preview Simulation")) {
                    LabeledContent(String(localized: "Time")) {
                        HStack(spacing: Space.sm) {
                            Slider(
                                value: Binding(
                                    get: { Double(model.previewState.totalMinutes) },
                                    set: { model.previewState.totalMinutes = Int($0) }
                                ),
                                in: 0...1439,
                                step: 1
                            )
                            .frame(width: 112)
                            Text(model.previewState.formattedTime)
                                .font(.callout.monospacedDigit())
                                .frame(width: 44, alignment: .trailing)
                        }
                    }
                    LabeledContent(String(localized: "Battery")) {
                        HStack(spacing: Space.sm) {
                            Slider(
                                value: Binding(
                                    get: { Double(model.previewState.battery) },
                                    set: { model.previewState.battery = Int($0) }
                                ),
                                in: 0...100,
                                step: 5
                            )
                            .frame(width: 112)
                            Text("\(model.previewState.battery)%")
                                .font(.callout.monospacedDigit())
                                .frame(width: 44, alignment: .trailing)
                        }
                    }
                    if model.previewState != .default {
                        Button(String(localized: "Reset Preview")) {
                            model.previewState = .default
                        }
                        .controlSize(.small)
                    }
                }
            }
            .formStyle(.grouped)
            .frame(minWidth: 320, idealWidth: 360, maxWidth: 420)
            .onChange(of: model.activeDocument) { _, _ in
                model.recompileDesigner()
            }
            .onChange(of: model.previewState) { _, _ in
                model.recompileDesigner()
            }
        }
        .navigationTitle(String(localized: "Designer"))
    }

    private func rgbBinding(_ keyPath: WritableKeyPath<DialDocument, ApexWatchKit.RGBColor>) -> Binding<Color> {
        Binding(
            get: {
                let c = model.activeDocument[keyPath: keyPath]
                return Color(red: c.r, green: c.g, blue: c.b)
            },
            set: { newColor in
                let ns = NSColor(newColor).usingColorSpace(.sRGB) ?? NSColor.white
                model.activeDocument[keyPath: keyPath] = ApexWatchKit.RGBColor(
                    r: Double(ns.redComponent),
                    g: Double(ns.greenComponent),
                    b: Double(ns.blueComponent)
                )
            }
        )
    }
}
