import ApexWatchKit
import SwiftUI

struct GalleryPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                PageHeader(
                    symbol: "square.grid.2x2",
                    title: String(localized: "Watchface Gallery"),
                    summary: String(localized: "Built-in faces and your own designs, ready to send to the watch.")
                ) {
                    Button(String(localized: "Import .bin…")) {
                        model.importDialWithPanel()
                    }
                    .buttonStyle(.bordered)

                    Button(String(localized: "New Design")) {
                        model.customizeInDesigner(DialDocument.presets[0])
                    }
                    .buttonStyle(.borderedProminent)
                }

                if let progress = model.uploadProgress {
                    VStack(alignment: .leading, spacing: Space.sm) {
                        HStack {
                            Text(progress.dialName)
                                .font(.headline)
                            Spacer()
                            Text(progress.statusText)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                        ProgressView(value: progress.fraction)
                        Text("\(Int(progress.fraction * 100))% (\(progress.sentBytes) / \(progress.totalBytes) B)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(Space.md)
                    .cardBackground(Radius.banner, highlighted: true)
                } else if let banner = model.statusBanner {
                    HStack(spacing: Space.sm) {
                        Image(systemName: "checkmark.circle")
                            .foregroundStyle(Palette.accentText)
                        Text(banner)
                            .font(.callout)
                        Spacer()
                    }
                    .padding(Space.md)
                    .cardBackground(Radius.banner)
                }

                if let imported = model.importedDial {
                    Text(String(localized: "Imported Binary"))
                        .font(.headline)
                    Card {
                        HStack(spacing: Space.lg) {
                            if let cg = imported.previewImage {
                                Image(nsImage: NSImage(cgImage: cg, size: NSSize(width: imported.previewWidth, height: imported.previewHeight)))
                                    .resizable()
                                    .aspectRatio(240.0 / 280.0, contentMode: .fit)
                                    .frame(height: 140)
                                    .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                                            .strokeBorder(.separator, lineWidth: 1)
                                    )
                            }
                            VStack(alignment: .leading, spacing: Space.sm) {
                                Text(model.importedDialName ?? String(localized: "Imported Dial"))
                                    .font(.headline)
                                HStack(spacing: Space.sm) {
                                    Tag(text: String(format: "%.1f KB", Double(imported.totalBytes) / 1024.0), symbol: "internaldrive")
                                    Tag(text: String(localized: "\(imported.layerTypes.count) layers"), symbol: "square.3.layers.3d")
                                }
                                if !imported.dialID.isEmpty {
                                    Text(imported.dialID)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                                HStack(spacing: Space.sm) {
                                    Button(String(localized: "Push to Watch")) {
                                        model.pushRawDial(name: model.importedDialName ?? "Imported", data: imported.rawData)
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .disabled(model.isBusy)

                                    Button(String(localized: "Dismiss")) {
                                        model.importedDial = nil
                                        model.importedDialName = nil
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                            Spacer()
                        }
                    }
                }

                if !model.customDials.isEmpty {
                    Text(String(localized: "Custom Designs"))
                        .font(.headline)
                    dialGrid(model.customDials)
                }

                Text(String(localized: "Digital"))
                    .font(.headline)
                dialGrid(model.presets.filter { !$0.style.isAnalog })
                Text(String(localized: "Analog"))
                    .font(.headline)
                dialGrid(model.presets.filter(\.style.isAnalog))
            }
            .padding(Space.margin)
        }
        .navigationTitle(String(localized: "Gallery"))
    }

    private func dialGrid(_ items: [DialDocument]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: Space.lg)], spacing: Space.lg) {
            ForEach(items) { doc in
                Card {
                    VStack(spacing: Space.md) {
                        if let img = model.presetPreviews[doc.id] {
                            Image(nsImage: img)
                                .resizable()
                                .aspectRatio(240.0 / 280.0, contentMode: .fit)
                                .frame(height: 196)
                                .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                                        .strokeBorder(.separator, lineWidth: 1)
                                )
                        }

                        HStack {
                            Text(doc.name)
                                .font(.headline)
                            Spacer()
                            if let bytes = model.presetSizes[doc.id] {
                                Tag(text: String(format: "%.0f KB", Double(bytes) / 1024.0), symbol: "internaldrive")
                            }
                        }

                        HStack(spacing: Space.sm) {
                            Button(String(localized: "Customize")) {
                                model.customizeInDesigner(doc)
                            }
                            .buttonStyle(.bordered)

                            Spacer()

                            Button(String(localized: "Push")) {
                                model.pushDial(doc)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(model.isBusy)
                        }
                    }
                }
            }
        }
        .gridProbe("gallery-\(items.first?.name ?? "empty")", area: "detail")
    }
}
