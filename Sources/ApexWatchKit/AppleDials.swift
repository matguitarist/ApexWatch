import AppKit
import CoreGraphics
import CoreText
import Foundation

public struct GeneratedDial: @unchecked Sendable {
    public let name: String
    public let binary: Data
    public let preview: CGContext

    public init(name: String, binary: Data, preview: CGContext) {
        self.name = name
        self.binary = binary
        self.preview = preview
    }
}

public enum AppleDials {
    /// Names on the faces follow the app's language. The Android build asks for each language in turn.
    @TaskLocal public static var isFrench = Bundle.main.preferredLocalizations.first?.hasPrefix("fr") == true

    static var weekdays: [String] {
        isFrench ? ["DIM", "LUN", "MAR", "MER", "JEU", "VEN", "SAM"] : ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    }
    static var months: [String] {
        isFrench ? ["JAN", "FÉV", "MAR", "AVR", "MAI", "JUN", "JUL", "AOÛ", "SEP", "OCT", "NOV", "DÉC"]
            : ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    }
    /// A short label drawn on a face.
    static func label(_ english: String) -> String {
        guard isFrench else { return english }
        return ["STEPS": "PAS", "STP": "PAS", "HR": "FC"][english] ?? english
    }

    public static func buildAll() -> [GeneratedDial] {
        DialDocument.presets.map { build(from: $0) }
    }

    public static func build(from doc: DialDocument, preview: DialPreviewState = .default) -> GeneratedDial {
        switch doc.style {
        case .modular:         return buildModular(doc: doc, preview: preview)
        case .ultra:           return buildUltra(doc: doc, preview: preview)
        case .california:      return buildCalifornia(doc: doc, preview: preview)
        case .meridian:        return buildMeridian(doc: doc, preview: preview)
        case .numeralsDuo:     return buildNumeralsDuo(doc: doc, preview: preview)
        case .chronograph:     return buildChronograph(doc: doc, preview: preview)
        case .activityDigital: return buildActivityDigital(doc: doc, preview: preview)
        case .minimalist:      return buildMinimalist(doc: doc, preview: preview)
        case .galaxyUltra:     return buildGalaxyUltra(doc: doc, preview: preview)
        case .pixelConcentric: return buildPixelConcentric(doc: doc, preview: preview)
        case .garminSport:     return buildGarminSport(doc: doc, preview: preview)
        case .retroDigital:    return buildRetroDigital(doc: doc, preview: preview)
        case .field:           return MoreDials.field(doc, preview)
        case .diver:           return MoreDials.diver(doc, preview)
        case .roman:           return MoreDials.roman(doc, preview)
        case .pilot:           return MoreDials.pilot(doc, preview)
        case .bauhaus:         return MoreDials.bauhaus(doc, preview)
        case .aurora:          return MoreDials.aurora(doc, preview)
        case .dashboard:       return MoreDials.dashboard(doc, preview)
        case .terminal:        return MoreDials.terminal(doc, preview)
        case .horizon:         return MoreDials.horizon(doc, preview)
        case .neon:            return MoreDials.neon(doc, preview)
        case .arcade:          return MoreDials.arcade(doc, preview)
        case .night:           return MoreDials.night(doc, preview)
        }
    }

    static func drawPhotoBackground(into bg: CGContext, doc: DialDocument, width: Int, height: Int) {
        guard let data = doc.backgroundImageData,
              let nsImg = NSImage(data: data),
              let cgImg = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        let cw = CGFloat(width), ch = CGFloat(height)
        let iw = CGFloat(cgImg.width), ih = CGFloat(cgImg.height)
        guard iw > 0, ih > 0 else { return }
        let scale = max(cw / iw, ch / ih)
        let dw = iw * scale
        let dh = ih * scale
        let dx = (cw - dw) / 2.0
        let dy = (ch - dh) / 2.0

        bg.saveGState()
        bg.translateBy(x: 0, y: ch)
        bg.scaleBy(x: 1, y: -1)
        bg.interpolationQuality = .high
        bg.draw(cgImg, in: CGRect(x: dx, y: dy, width: dw, height: dh))
        bg.restoreGState()

        let dim = max(0.0, min(0.9, doc.backgroundDim))
        if dim > 0 {
            bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: dim))
            bg.fill(CGRect(x: 0, y: 0, width: cw, height: ch))
        }
    }

    private static func drawCenteredDigits(_ digits: [Int], sprites: [CGContext], into ctx: CGContext, centerX: CGFloat, y: CGFloat, digitW: CGFloat) {
        let totalW = CGFloat(digits.count) * digitW
        let startX = centerX - totalW / 2.0
        for (i, d) in digits.enumerated() where d >= 0 && d < sprites.count {
            DialGFX.drawSprite(sprites[d], into: ctx, x: startX + CGFloat(i) * digitW, y: y)
        }
    }

    // MARK: - 1. Apple Watch Modular

    public static func buildModular(doc: DialDocument = DialDocument.presets[2], preview: DialPreviewState = .default) -> GeneratedDial {
        let w = 240, h = 280
        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawPhotoBackground(into: bg, doc: doc, width: w, height: h)

        let bezel = CGPath(roundedRect: CGRect(x: 4, y: 4, width: 232, height: 272), cornerWidth: 32, cornerHeight: 32, transform: nil)
        bg.addPath(bezel)
        bg.setStrokeColor(CGColor(red: 0.16, green: 0.18, blue: 0.22, alpha: 0.7))
        bg.setLineWidth(1.2)
        bg.strokePath()

        let digitColor = doc.digitColor.cgColor
        bg.setFillColor(digitColor)
        bg.fillEllipse(in: CGRect(x: 116, y: 92, width: 8, height: 8))
        bg.fillEllipse(in: CGRect(x: 116, y: 120, width: 8, height: 8))

        let anyBottom = doc.showHeartRate || doc.showSteps || doc.showCalories
        if anyBottom {
            bg.setFillColor(CGColor(red: 0.18, green: 0.20, blue: 0.24, alpha: 0.8))
            bg.fill(CGRect(x: 16, y: 168, width: 208, height: 1))
        }

        let cardY: CGFloat = 180
        let cardH: CGFloat = 78
        let cardW: CGFloat = 66
        let cardXs: [CGFloat] = [14, 87, 160]
        let cardVisible = [doc.showHeartRate, doc.showSteps, doc.showCalories]
        let accent = doc.accent.cgColor
        let cardLabels = ["BPM", label("STEPS"), "KCAL"]
        let cardColors: [CGColor] = [accent, accent, accent]
        let labelFont = DialGFX.systemFont(size: 11, weight: .bold, design: .rounded)
        for i in 0..<3 where cardVisible[i] {
            let rect = CGRect(x: cardXs[i], y: cardY, width: cardW, height: cardH)
            let path = CGPath(roundedRect: rect, cornerWidth: 14, cornerHeight: 14, transform: nil)
            bg.addPath(path)
            bg.setFillColor(CGColor(red: 0.09, green: 0.10, blue: 0.12, alpha: 1.0))
            bg.fillPath()

            let bar = CGPath(roundedRect: CGRect(x: cardXs[i] + 18, y: cardY + 9, width: 30, height: 3.5), cornerWidth: 1.75, cornerHeight: 1.75, transform: nil)
            bg.addPath(bar)
            bg.setFillColor(cardColors[i])
            bg.fillPath()

            let lbl = DialGFX.renderText(cardLabels[i], width: 56, height: 16, font: labelFont, color: cardColors[i])
            DialGFX.drawSprite(lbl, into: bg, x: cardXs[i] + 5, y: cardY + 52)
        }

        let timeFont = DialGFX.systemFont(size: 64, weight: .bold, design: .rounded)
        let timeCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 44, height: 68, font: timeFont, color: digitColor) }
        let timeImgs = timeCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let dateFont = DialGFX.systemFont(size: 18, weight: .semibold, design: .rounded)
        let wkColor = doc.accent.cgColor
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 48, height: 22, font: dateFont, color: wkColor) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 22, font: dateFont, color: wkColor) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let ampmFont = DialGFX.systemFont(size: 12, weight: .bold, design: .rounded)
        let ampmCtxs = ["AM", "PM"].map { DialGFX.renderText($0, width: 28, height: 16, font: ampmFont, color: CGColor(red: 0.65, green: 0.70, blue: 0.78, alpha: 1)) }
        let ampmImgs = ampmCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let battCtxs = DialGFX.renderBatteryIcons(width: 28, height: 14, accent: doc.accent.cgColor)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let statFont = DialGFX.systemFont(size: 16, weight: .bold, design: .rounded)
        let statCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: statFont, color: digitColor) }
        let statImgs = statCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        if doc.showWeekday { DialGFX.drawSprite(wkCtxs[preview.weekday % 7], into: comp, x: 20, y: 24) }
        if doc.showDate {
            let dx: CGFloat = doc.showWeekday ? 72 : 20
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[0]], into: comp, x: dx, y: 24)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[1]], into: comp, x: dx + 12, y: 24)
        }
        if doc.showBattery { DialGFX.drawSprite(battCtxs[preview.batteryIndex], into: comp, x: 192, y: 28) }
        DialGFX.drawSprite(ampmCtxs[preview.isPM ? 1 : 0], into: comp, x: 192, y: 50)

        DialGFX.drawSprite(timeCtxs[preview.hourDigits[0]], into: comp, x: 20, y: 74)
        DialGFX.drawSprite(timeCtxs[preview.hourDigits[1]], into: comp, x: 66, y: 74)
        DialGFX.drawSprite(timeCtxs[preview.minuteDigits[0]], into: comp, x: 130, y: 74)
        DialGFX.drawSprite(timeCtxs[preview.minuteDigits[1]], into: comp, x: 176, y: 74)

        if doc.showHeartRate {
            drawCenteredDigits(preview.digits(of: preview.heartRate), sprites: statCtxs, into: comp, centerX: 47, y: 204, digitW: 12)
        }
        if doc.showSteps {
            drawCenteredDigits(preview.digits(of: preview.steps), sprites: statCtxs, into: comp, centerX: 120, y: 204, digitW: 12)
        }
        if doc.showCalories {
            drawCenteredDigits(preview.digits(of: preview.calories), sprites: statCtxs, into: comp, centerX: 193, y: 204, digitW: 12)
        }

        var layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
            .slot(kind: .hourTens, x: 20, y: 74, images: Array(timeImgs.prefix(3))),
            .slot(kind: .hourOnes, x: 66, y: 74, images: timeImgs),
            .slot(kind: .minuteTens, x: 130, y: 74, images: Array(timeImgs.prefix(6))),
            .slot(kind: .minuteOnes, x: 176, y: 74, images: timeImgs),
            .slot(kind: .amPm, x: 192, y: 50, images: ampmImgs),
        ]
        if doc.showWeekday { layers.append(.slot(kind: .weekday, x: 20, y: 24, images: wkImgs)) }
        if doc.showDate {
            let dx = doc.showWeekday ? 72 : 20
            layers.append(.slot(kind: .dayTens, x: dx, y: 24, images: dayImgs))
            layers.append(.slot(kind: .dayOnes, x: dx + 12, y: 24, images: dayImgs))
        }
        if doc.showBattery { layers.append(.slot(kind: .batteryIcon, x: 192, y: 28, images: battImgs)) }
        if doc.showHeartRate { layers.append(.counter(kind: .heartRate, x: 24, y: 204, boxW: 46, boxH: 20, digits: 3, align: 1, spacing: 0, images: statImgs)) }
        if doc.showSteps { layers.append(.counter(kind: .steps, x: 92, y: 204, boxW: 56, boxH: 20, digits: 5, align: 1, spacing: 0, images: statImgs)) }
        if doc.showCalories { layers.append(.counter(kind: .calories, x: 170, y: 204, boxW: 46, boxH: 20, digits: 4, align: 1, spacing: 0, images: statImgs)) }

        let bin = DialBinary.build(dialID: "9990002000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "apple_modular", binary: bin, preview: comp)
    }

    // MARK: - 2. Apple Watch Ultra Modular

    public static func buildUltra(doc: DialDocument = DialDocument.presets[1], preview: DialPreviewState = .default) -> GeneratedDial {
        let w = 240, h = 280
        let ultraAccent = doc.accent.cgColor
        let digitColor = doc.digitColor.cgColor
        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawPhotoBackground(into: bg, doc: doc, width: w, height: h)

        for i in 0..<24 {
            let x = CGFloat(24 + i * 8)
            let isMajor = (i % 4 == 0)
            bg.setFillColor(isMajor ? ultraAccent : CGColor(red: 0.30, green: 0.32, blue: 0.36, alpha: 0.9))
            bg.fill(CGRect(x: x, y: 8, width: 2, height: isMajor ? 7 : 4))
            bg.fill(CGRect(x: x, y: 268 - (isMajor ? 7 : 4), width: 2, height: isMajor ? 7 : 4))
        }

        let anyBottom = doc.showHeartRate || doc.showSteps || doc.showCalories
        if anyBottom {
            let bar = CGPath(roundedRect: CGRect(x: 14, y: 186, width: 212, height: 64), cornerWidth: 16, cornerHeight: 16, transform: nil)
            bg.addPath(bar)
            bg.setFillColor(CGColor(red: 0.08, green: 0.09, blue: 0.10, alpha: 1.0))
            bg.fillPath()
            bg.addPath(bar)
            bg.setStrokeColor(ultraAccent.copy(alpha: 0.35) ?? ultraAccent)
            bg.setLineWidth(1.0)
            bg.strokePath()

            bg.setFillColor(CGColor(red: 0.22, green: 0.24, blue: 0.28, alpha: 0.8))
            bg.fill(CGRect(x: 84, y: 198, width: 1, height: 40))
            bg.fill(CGRect(x: 156, y: 198, width: 1, height: 40))

            let lblFont = DialGFX.systemFont(size: 10, weight: .bold, design: .monospaced)
            let labels = [label("HR"), label("STEPS"), "KCAL"]
            let visible = [doc.showHeartRate, doc.showSteps, doc.showCalories]
            let lx: [CGFloat] = [24, 94, 166]
            for i in 0..<3 where visible[i] {
                let l = DialGFX.renderText(labels[i], width: 52, height: 14, font: lblFont, color: ultraAccent)
                DialGFX.drawSprite(l, into: bg, x: lx[i], y: 194)
            }
        }

        bg.setFillColor(ultraAccent)
        bg.fillEllipse(in: CGRect(x: 116, y: 102, width: 8, height: 8))
        bg.fillEllipse(in: CGRect(x: 116, y: 132, width: 8, height: 8))

        let timeFont = DialGFX.systemFont(size: 68, weight: .heavy, design: .rounded)
        let timeCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 46, height: 74, font: timeFont, color: ultraAccent) }
        let timeImgs = timeCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let topFont = DialGFX.systemFont(size: 15, weight: .bold, design: .monospaced)
        let monCtxs = months.map { DialGFX.renderText($0, width: 38, height: 20, font: topFont, color: digitColor) }
        let monImgs = monCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 38, height: 20, font: topFont, color: ultraAccent) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: topFont, color: ultraAccent) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let battCtxs = DialGFX.renderBatteryIcons(width: 28, height: 14, accent: doc.accent.cgColor)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let statFont = DialGFX.systemFont(size: 16, weight: .bold, design: .monospaced)
        let statCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: statFont, color: digitColor) }
        let statImgs = statCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        if doc.showWeekday { DialGFX.drawSprite(wkCtxs[preview.weekday % 7], into: comp, x: 20, y: 30) }
        if doc.showDate {
            let mx: CGFloat = doc.showWeekday ? 64 : 20
            DialGFX.drawSprite(monCtxs[11], into: comp, x: mx, y: 30)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[0]], into: comp, x: mx + 42, y: 30)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[1]], into: comp, x: mx + 54, y: 30)
        }
        if doc.showBattery { DialGFX.drawSprite(battCtxs[preview.batteryIndex], into: comp, x: 192, y: 33) }

        DialGFX.drawSprite(timeCtxs[preview.hourDigits[0]], into: comp, x: 18, y: 84)
        DialGFX.drawSprite(timeCtxs[preview.hourDigits[1]], into: comp, x: 66, y: 84)
        DialGFX.drawSprite(timeCtxs[preview.minuteDigits[0]], into: comp, x: 128, y: 84)
        DialGFX.drawSprite(timeCtxs[preview.minuteDigits[1]], into: comp, x: 176, y: 84)

        if doc.showHeartRate {
            drawCenteredDigits(preview.digits(of: preview.heartRate), sprites: statCtxs, into: comp, centerX: 49, y: 218, digitW: 12)
        }
        if doc.showSteps {
            drawCenteredDigits(preview.digits(of: preview.steps), sprites: statCtxs, into: comp, centerX: 120, y: 218, digitW: 12)
        }
        if doc.showCalories {
            drawCenteredDigits(preview.digits(of: preview.calories), sprites: statCtxs, into: comp, centerX: 191, y: 218, digitW: 12)
        }

        var layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
            .slot(kind: .hourTens, x: 18, y: 84, images: Array(timeImgs.prefix(3))),
            .slot(kind: .hourOnes, x: 66, y: 84, images: timeImgs),
            .slot(kind: .minuteTens, x: 128, y: 84, images: Array(timeImgs.prefix(6))),
            .slot(kind: .minuteOnes, x: 176, y: 84, images: timeImgs),
        ]
        if doc.showWeekday { layers.append(.slot(kind: .weekday, x: 20, y: 30, images: wkImgs)) }
        if doc.showDate {
            let mx = doc.showWeekday ? 64 : 20
            layers.append(.slot(kind: .monthName, x: mx, y: 30, images: monImgs))
            layers.append(.slot(kind: .dayTens, x: mx + 42, y: 30, images: dayImgs))
            layers.append(.slot(kind: .dayOnes, x: mx + 54, y: 30, images: dayImgs))
        }
        if doc.showBattery { layers.append(.slot(kind: .batteryIcon, x: 192, y: 33, images: battImgs)) }
        if doc.showHeartRate { layers.append(.counter(kind: .heartRate, x: 26, y: 218, boxW: 46, boxH: 20, digits: 3, align: 1, spacing: 0, images: statImgs)) }
        if doc.showSteps { layers.append(.counter(kind: .steps, x: 92, y: 218, boxW: 56, boxH: 20, digits: 5, align: 1, spacing: 0, images: statImgs)) }
        if doc.showCalories { layers.append(.counter(kind: .calories, x: 168, y: 218, boxW: 46, boxH: 20, digits: 4, align: 1, spacing: 0, images: statImgs)) }

        let bin = DialBinary.build(dialID: "9990003000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "apple_ultra", binary: bin, preview: comp)
    }

    // MARK: - 3. Apple Watch California

    public static func buildCalifornia(doc: DialDocument = DialDocument.presets[3], preview: DialPreviewState = .default) -> GeneratedDial {
        let w = 240, h = 280
        let cx: CGFloat = 120, cy: CGFloat = 140
        let accent = doc.accent.cgColor
        let bg = DialGFX.makeContext(width: w, height: h)

        let cs = CGColorSpaceCreateDeviceRGB()
        let gradColors = [
            CGColor(red: 0.07, green: 0.13, blue: 0.24, alpha: 1.0),
            CGColor(red: 0.02, green: 0.05, blue: 0.10, alpha: 1.0),
            CGColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 1.0),
        ] as CFArray
        if let grad = CGGradient(colorsSpace: cs, colors: gradColors, locations: [0.0, 0.72, 1.0]) {
            bg.drawRadialGradient(grad, startCenter: CGPoint(x: cx, y: cy), startRadius: 0, endCenter: CGPoint(x: cx, y: cy), endRadius: 150, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        drawPhotoBackground(into: bg, doc: doc, width: w, height: h)

        let outerR: CGFloat = 108
        for i in 0..<60 {
            let angle = CGFloat(i) * (.pi * 2.0 / 60.0) - .pi / 2
            let isHour = (i % 5 == 0)
            let r1 = outerR - (isHour ? 10 : 5)
            let r2 = outerR
            bg.beginPath()
            bg.move(to: CGPoint(x: cx + cos(angle) * r1, y: cy + sin(angle) * r1))
            bg.addLine(to: CGPoint(x: cx + cos(angle) * r2, y: cy + sin(angle) * r2))
            bg.setStrokeColor(isHour ? CGColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 0.95) : CGColor(red: 0.55, green: 0.62, blue: 0.72, alpha: 0.5))
            bg.setLineWidth(isHour ? 2.2 : 1.0)
            bg.strokePath()
        }

        let idxFont = DialGFX.systemFont(size: 20, weight: .semibold, design: .serif)
        let cream = CGColor(red: 0.96, green: 0.94, blue: 0.88, alpha: 1.0)
        let idxRadius: CGFloat = 82

        bg.beginPath()
        bg.move(to: CGPoint(x: cx - 7, y: cy - idxRadius - 6))
        bg.addLine(to: CGPoint(x: cx + 7, y: cy - idxRadius - 6))
        bg.addLine(to: CGPoint(x: cx, y: cy - idxRadius + 7))
        bg.closePath()
        bg.setFillColor(cream)
        bg.fillPath()

        bg.setFillColor(cream)
        bg.fill(CGRect(x: cx + idxRadius - 10, y: cy - 2, width: 16, height: 4))
        bg.fill(CGRect(x: cx - idxRadius - 6, y: cy - 2, width: 16, height: 4))

        let labels: [(hour: Int, text: String)] = [
            (1, "I"), (2, "II"), (4, "4"), (5, "5"),
            (7, "7"), (8, "8"), (10, "X"), (11, "XI"),
        ]
        for item in labels {
            let angle = CGFloat(item.hour) * (.pi / 6.0) - .pi / 2
            let tx = cx + cos(angle) * idxRadius - 16
            let ty = cy + sin(angle) * idxRadius - 12
            let s = DialGFX.renderText(item.text, width: 32, height: 24, font: idxFont, color: cream)
            DialGFX.drawSprite(s, into: bg, x: tx, y: ty)
        }

        let dateFont = DialGFX.systemFont(size: 13, weight: .bold, design: .rounded)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 36, height: 16, font: dateFont, color: accent) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 10, height: 16, font: dateFont, color: accent) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let battCtxs = DialGFX.renderBatteryIcons(width: 24, height: 12, accent: doc.accent.cgColor)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let (hourCtx, minCtx, secCtx) = makeAnalogHands(hollow: doc.handStyle == .hollow, secondColor: accent, hourFill: cream)

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        if doc.showWeekday { DialGFX.drawSprite(wkCtxs[preview.weekday % 7], into: comp, x: 92, y: 190) }
        if doc.showDate {
            let dx: CGFloat = doc.showWeekday ? 128 : 110
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[0]], into: comp, x: dx, y: 190)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[1]], into: comp, x: dx + 10, y: 190)
        }
        if doc.showBattery { DialGFX.drawSprite(battCtxs[preview.batteryIndex], into: comp, x: 108, y: 12) }
        DialGFX.drawRotatedSprite(hourCtx, into: comp, x: 111, y: 72, pivotX: 9, pivotY: 68, degrees: preview.hourAngleDeg)
        DialGFX.drawRotatedSprite(minCtx, into: comp, x: 112, y: 36, pivotX: 8, pivotY: 104, degrees: preview.minuteAngleDeg)
        DialGFX.drawRotatedSprite(secCtx, into: comp, x: 116, y: 36, pivotX: 4, pivotY: 104, degrees: 180)

        var layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
        ]
        if doc.showWeekday { layers.append(.slot(kind: .weekday, x: 92, y: 190, images: wkImgs)) }
        if doc.showDate {
            let dx = doc.showWeekday ? 128 : 110
            layers.append(.slot(kind: .dayTens, x: dx, y: 190, images: dayImgs))
            layers.append(.slot(kind: .dayOnes, x: dx + 10, y: 190, images: dayImgs))
        }
        if doc.showBattery { layers.append(.slot(kind: .batteryIcon, x: 108, y: 12, images: battImgs)) }
        layers.append(.hand(kind: .hour, x: 111, y: 72, pivotX: 9, pivotY: 68, image: LVGLImage.from(context: hourCtx, hasAlpha: true)))
        layers.append(.hand(kind: .minute, x: 112, y: 36, pivotX: 8, pivotY: 104, image: LVGLImage.from(context: minCtx, hasAlpha: true)))
        layers.append(.hand(kind: .second, x: 116, y: 36, pivotX: 4, pivotY: 104, image: LVGLImage.from(context: secCtx, hasAlpha: true)))

        let bin = DialBinary.build(dialID: "9990004000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "apple_california", binary: bin, preview: comp)
    }

    // MARK: - 4. Apple Watch Meridian

    public static func buildMeridian(doc: DialDocument = DialDocument.presets[0], preview: DialPreviewState = .default) -> GeneratedDial {
        let w = 240, h = 280
        let cx: CGFloat = 120, cy: CGFloat = 140
        let iceBlue = doc.accent.cgColor
        let iceDim  = iceBlue.copy(alpha: 0.85) ?? iceBlue
        let digitColor = doc.digitColor.cgColor
        let subFill = CGColor(red: 0.075, green: 0.095, blue: 0.125, alpha: 1.0)

        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawPhotoBackground(into: bg, doc: doc, width: w, height: h)

        let tickLen: CGFloat = 20
        let tickW: CGFloat = 3.6
        let rx: CGFloat = 104, ry: CGFloat = 124
        for i in 0..<12 {
            let angle = CGFloat(i) * (.pi / 6.0) - .pi / 2
            let dx = cos(angle), dy = sin(angle)
            let t = pow(pow(abs(dx) / rx, 4.5) + pow(abs(dy) / ry, 4.5), -1.0 / 4.5)
            let ex = cx + dx * t
            let ey = cy + dy * t
            let sx = ex - dx * tickLen
            let sy = ey - dy * tickLen

            bg.beginPath()
            bg.move(to: CGPoint(x: sx, y: sy))
            bg.addLine(to: CGPoint(x: ex, y: ey))
            bg.setStrokeColor(iceBlue)
            bg.setLineWidth(tickW)
            bg.setLineCap(.round)
            bg.strokePath()
        }

        let subR: CGFloat = 27
        let leftCenter   = CGPoint(x: 75, y: 144)
        let rightCenter  = CGPoint(x: 165, y: 144)
        let bottomCenter = CGPoint(x: 120, y: 199)
        let tinyFont = DialGFX.systemFont(size: 9.5, weight: .semibold, design: .rounded)

        if doc.showCalories {
            bg.setFillColor(subFill)
            bg.fillEllipse(in: CGRect(x: leftCenter.x - subR, y: leftCenter.y - subR, width: subR * 2, height: subR * 2))
            bg.beginPath()
            bg.addArc(center: leftCenter, radius: subR - 4.5, startAngle: .pi * 0.78, endAngle: .pi * 1.45, clockwise: false)
            bg.setStrokeColor(iceBlue.copy(alpha: 0.35) ?? iceBlue)
            bg.setLineWidth(4.8)
            bg.setLineCap(.round)
            bg.strokePath()
            bg.setFillColor(iceBlue)
            bg.fillEllipse(in: CGRect(x: leftCenter.x - 14, y: leftCenter.y - 21.5, width: 6, height: 6))
            let kcalLbl = DialGFX.renderText("KCAL", width: 38, height: 14, font: tinyFont, color: iceDim)
            DialGFX.drawSprite(kcalLbl, into: bg, x: leftCenter.x - 19, y: leftCenter.y + 9)
        }

        if doc.showHeartRate {
            bg.setFillColor(subFill)
            bg.fillEllipse(in: CGRect(x: rightCenter.x - subR, y: rightCenter.y - subR, width: subR * 2, height: subR * 2))
            let bpmLbl = DialGFX.renderText("BPM", width: 34, height: 14, font: tinyFont, color: iceDim)
            DialGFX.drawSprite(bpmLbl, into: bg, x: rightCenter.x - 17, y: rightCenter.y + 9)
            let hx = rightCenter.x, hy = rightCenter.y - 16
            bg.setFillColor(iceBlue)
            bg.fillEllipse(in: CGRect(x: hx - 4.2, y: hy - 2.8, width: 4.8, height: 4.8))
            bg.fillEllipse(in: CGRect(x: hx - 0.6, y: hy - 2.8, width: 4.8, height: 4.8))
            bg.beginPath()
            bg.move(to: CGPoint(x: hx - 4.2, y: hy))
            bg.addLine(to: CGPoint(x: hx + 4.2, y: hy))
            bg.addLine(to: CGPoint(x: hx, y: hy + 5.2))
            bg.closePath()
            bg.fillPath()
        }

        if doc.showSteps {
            bg.setFillColor(subFill)
            bg.fillEllipse(in: CGRect(x: bottomCenter.x - subR, y: bottomCenter.y - subR, width: subR * 2, height: subR * 2))
            let stepsLbl = DialGFX.renderText(label("STEPS"), width: 42, height: 14, font: tinyFont, color: iceDim)
            DialGFX.drawSprite(stepsLbl, into: bg, x: bottomCenter.x - 21, y: bottomCenter.y + 8)
        }

        let battCtxs = DialGFX.renderBatteryIcons(width: 24, height: 12, accent: doc.accent.cgColor)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let topFont = DialGFX.systemFont(size: 18, weight: .semibold, design: .rounded)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 48, height: 22, font: topFont, color: iceBlue) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 22, font: topFont, color: iceBlue) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let statFont = DialGFX.systemFont(size: 16, weight: .bold, design: .rounded)
        let statCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 18, font: statFont, color: digitColor) }
        let statImgs = statCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let stepFont = DialGFX.systemFont(size: 13, weight: .bold, design: .rounded)
        let stepCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 10, height: 16, font: stepFont, color: digitColor) }
        let stepImgs = stepCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let (hourCtx, minCtx, secCtx) = makeAnalogHands(hollow: doc.handStyle == .hollow, secondColor: iceBlue, hourFill: digitColor)

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        if doc.showBattery { DialGFX.drawSprite(battCtxs[preview.batteryIndex], into: comp, x: 108, y: 48) }
        if doc.showWeekday { DialGFX.drawSprite(wkCtxs[preview.weekday % 7], into: comp, x: doc.showDate ? 84 : 96, y: 74) }
        if doc.showDate {
            let dx: CGFloat = doc.showWeekday ? 134 : 108
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[0]], into: comp, x: dx, y: 74)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[1]], into: comp, x: dx + 12, y: 74)
        }
        if doc.showCalories {
            drawCenteredDigits(preview.digits(of: preview.calories), sprites: statCtxs, into: comp, centerX: 75, y: 134, digitW: 12)
        }
        if doc.showHeartRate {
            drawCenteredDigits(preview.digits(of: preview.heartRate), sprites: statCtxs, into: comp, centerX: 165, y: 134, digitW: 12)
        }
        if doc.showSteps {
            drawCenteredDigits(preview.digits(of: preview.steps), sprites: stepCtxs, into: comp, centerX: 120, y: 189, digitW: 10)
        }
        DialGFX.drawRotatedSprite(hourCtx, into: comp, x: 111, y: 72, pivotX: 9, pivotY: 68, degrees: preview.hourAngleDeg)
        DialGFX.drawRotatedSprite(minCtx, into: comp, x: 112, y: 36, pivotX: 8, pivotY: 104, degrees: preview.minuteAngleDeg)
        DialGFX.drawRotatedSprite(secCtx, into: comp, x: 116, y: 36, pivotX: 4, pivotY: 104, degrees: 180)

        var layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
        ]
        if doc.showBattery { layers.append(.slot(kind: .batteryIcon, x: 108, y: 48, images: battImgs)) }
        if doc.showWeekday { layers.append(.slot(kind: .weekday, x: doc.showDate ? 84 : 96, y: 74, images: wkImgs)) }
        if doc.showDate {
            let dx = doc.showWeekday ? 134 : 108
            layers.append(.slot(kind: .dayTens, x: dx, y: 74, images: dayImgs))
            layers.append(.slot(kind: .dayOnes, x: dx + 12, y: 74, images: dayImgs))
        }
        if doc.showCalories { layers.append(.counter(kind: .calories, x: 51, y: 134, boxW: 48, boxH: 18, digits: 4, align: 1, spacing: 0, images: statImgs)) }
        if doc.showHeartRate { layers.append(.counter(kind: .heartRate, x: 147, y: 134, boxW: 36, boxH: 18, digits: 3, align: 1, spacing: 0, images: statImgs)) }
        if doc.showSteps { layers.append(.counter(kind: .steps, x: 95, y: 189, boxW: 50, boxH: 16, digits: 5, align: 1, spacing: 0, images: stepImgs)) }
        layers.append(.hand(kind: .hour, x: 111, y: 72, pivotX: 9, pivotY: 68, image: LVGLImage.from(context: hourCtx, hasAlpha: true)))
        layers.append(.hand(kind: .minute, x: 112, y: 36, pivotX: 8, pivotY: 104, image: LVGLImage.from(context: minCtx, hasAlpha: true)))
        layers.append(.hand(kind: .second, x: 116, y: 36, pivotX: 4, pivotY: 104, image: LVGLImage.from(context: secCtx, hasAlpha: true)))

        let bin = DialBinary.build(dialID: "9990005000000000003", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "apple_meridian", binary: bin, preview: comp)
    }

    // MARK: - 5. Apple Watch Numerals Duo (Stacked 2x2 Bold SF Rounded)

    public static func buildNumeralsDuo(doc: DialDocument = DialDocument.presets[4], preview: DialPreviewState = .default) -> GeneratedDial {
        let w = 240, h = 280
        let accent = doc.accent.cgColor
        let digitColor = doc.digitColor.cgColor
        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawPhotoBackground(into: bg, doc: doc, width: w, height: h)

        // Subtle OLED bezel
        let bezel = CGPath(roundedRect: CGRect(x: 5, y: 5, width: 230, height: 270), cornerWidth: 34, cornerHeight: 34, transform: nil)
        bg.addPath(bezel)
        bg.setStrokeColor(accent.copy(alpha: 0.28) ?? accent)
        bg.setLineWidth(1.4)
        bg.strokePath()

        let hasPhoto = doc.backgroundImageData != nil
        let dw = hasPhoto ? 52 : 60
        let dh = hasPhoto ? 72 : 84
        let bigFont = DialGFX.systemFont(size: hasPhoto ? 68 : 80, weight: .heavy, design: .rounded)
        let digitBg: CGColor? = hasPhoto ? nil : CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        let hrCtxs = (0...9).map { DialGFX.renderText("\($0)", width: dw, height: dh, font: bigFont, color: accent, background: digitBg) }
        let hrImgs = hrCtxs.map { LVGLImage.from(context: $0, hasAlpha: hasPhoto) }
        let mnCtxs = (0...9).map { DialGFX.renderText("\($0)", width: dw, height: dh, font: bigFont, color: digitColor, background: digitBg) }
        let mnImgs = mnCtxs.map { LVGLImage.from(context: $0, hasAlpha: hasPhoto) }

        let topFont = DialGFX.systemFont(size: 16, weight: .bold, design: .rounded)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 44, height: 20, font: topFont, color: accent) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: topFont, color: accent) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let battCtxs = DialGFX.renderBatteryIcons(width: 26, height: 12, accent: accent)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let x1 = hasPhoto ? 60 : 52
        let x2 = hasPhoto ? 124 : 124
        let y1 = hasPhoto ? 62 : 56
        let y2 = hasPhoto ? 152 : 152

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        if doc.showWeekday { DialGFX.drawSprite(wkCtxs[preview.weekday % 7], into: comp, x: 24, y: 20) }
        if doc.showDate {
            let dx: CGFloat = doc.showWeekday ? 72 : 24
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[0]], into: comp, x: dx, y: 20)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[1]], into: comp, x: dx + 12, y: 20)
        }
        if doc.showBattery { DialGFX.drawSprite(battCtxs[preview.batteryIndex], into: comp, x: 190, y: 24) }

        DialGFX.drawSprite(hrCtxs[preview.hourDigits[0]], into: comp, x: CGFloat(x1), y: CGFloat(y1))
        DialGFX.drawSprite(hrCtxs[preview.hourDigits[1]], into: comp, x: CGFloat(x2), y: CGFloat(y1))
        DialGFX.drawSprite(mnCtxs[preview.minuteDigits[0]], into: comp, x: CGFloat(x1), y: CGFloat(y2))
        DialGFX.drawSprite(mnCtxs[preview.minuteDigits[1]], into: comp, x: CGFloat(x2), y: CGFloat(y2))

        var layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
            .slot(kind: .hourTens, x: x1, y: y1, images: Array(hrImgs.prefix(3))),
            .slot(kind: .hourOnes, x: x2, y: y1, images: hrImgs),
            .slot(kind: .minuteTens, x: x1, y: y2, images: Array(mnImgs.prefix(6))),
            .slot(kind: .minuteOnes, x: x2, y: y2, images: mnImgs),
        ]
        if doc.showWeekday { layers.append(.slot(kind: .weekday, x: 24, y: 20, images: wkImgs)) }
        if doc.showDate {
            let dx = doc.showWeekday ? 72 : 24
            layers.append(.slot(kind: .dayTens, x: dx, y: 20, images: dayImgs))
            layers.append(.slot(kind: .dayOnes, x: dx + 12, y: 20, images: dayImgs))
        }
        if doc.showBattery { layers.append(.slot(kind: .batteryIcon, x: 190, y: 24, images: battImgs)) }

        let bin = DialBinary.build(dialID: "9990006000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "apple_numerals_duo", binary: bin, preview: comp)
    }

    // MARK: - 6. Apple Watch Chronograph (Tachymeter Ring + 3 Subdials + Analog Hands)

    public static func buildChronograph(doc: DialDocument = DialDocument.presets[5], preview: DialPreviewState = .default) -> GeneratedDial {
        let w = 240, h = 280
        let cx: CGFloat = 120, cy: CGFloat = 140
        let accent = doc.accent.cgColor
        let digitColor = doc.digitColor.cgColor
        let subFill = CGColor(red: 0.07, green: 0.08, blue: 0.10, alpha: 1.0)

        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawPhotoBackground(into: bg, doc: doc, width: w, height: h)

        // Outer circular chronograph chapter ring + 60 ticks
        let outerR: CGFloat = 108
        bg.setStrokeColor(CGColor(red: 0.22, green: 0.24, blue: 0.28, alpha: 0.8))
        bg.setLineWidth(1.0)
        bg.strokeEllipse(in: CGRect(x: cx - outerR, y: cy - outerR, width: outerR * 2, height: outerR * 2))

        for i in 0..<60 {
            let angle = CGFloat(i) * (.pi * 2.0 / 60.0) - .pi / 2
            let isQuarter = (i % 15 == 0)
            let isHour = (i % 5 == 0)
            let r1 = outerR - (isQuarter ? 12 : (isHour ? 9 : 4))
            bg.beginPath()
            bg.move(to: CGPoint(x: cx + cos(angle) * r1, y: cy + sin(angle) * r1))
            bg.addLine(to: CGPoint(x: cx + cos(angle) * outerR, y: cy + sin(angle) * outerR))
            bg.setStrokeColor(isQuarter ? accent : (isHour ? digitColor : CGColor(red: 0.45, green: 0.48, blue: 0.54, alpha: 0.6)))
            bg.setLineWidth(isQuarter ? 2.6 : (isHour ? 1.8 : 0.9))
            bg.strokePath()
        }

        // 3 Chronograph ringed subdials
        let subR: CGFloat = 26
        let leftCenter   = CGPoint(x: 72, y: 140)
        let rightCenter  = CGPoint(x: 168, y: 140)
        let bottomCenter = CGPoint(x: 120, y: 192)
        let tinyFont = DialGFX.systemFont(size: 9, weight: .bold, design: .monospaced)

        func drawSubRing(center: CGPoint, label: String) {
            bg.setFillColor(subFill)
            bg.fillEllipse(in: CGRect(x: center.x - subR, y: center.y - subR, width: subR * 2, height: subR * 2))
            bg.setStrokeColor(accent.copy(alpha: 0.55) ?? accent)
            bg.setLineWidth(1.2)
            bg.strokeEllipse(in: CGRect(x: center.x - subR, y: center.y - subR, width: subR * 2, height: subR * 2))
            let l = DialGFX.renderText(label, width: 38, height: 12, font: tinyFont, color: accent)
            DialGFX.drawSprite(l, into: bg, x: center.x - 19, y: center.y + 8)
        }
        if doc.showCalories { drawSubRing(center: leftCenter, label: "KCAL") }
        if doc.showHeartRate { drawSubRing(center: rightCenter, label: "BPM") }
        if doc.showSteps { drawSubRing(center: bottomCenter, label: label("STEPS")) }

        let topFont = DialGFX.systemFont(size: 14, weight: .bold, design: .monospaced)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 36, height: 18, font: topFont, color: accent) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 10, height: 18, font: topFont, color: accent) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let battCtxs = DialGFX.renderBatteryIcons(width: 24, height: 12, accent: accent)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let statFont = DialGFX.systemFont(size: 14, weight: .bold, design: .monospaced)
        let statCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 10, height: 16, font: statFont, color: digitColor) }
        let statImgs = statCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let (hourCtx, minCtx, secCtx) = makeAnalogHands(hollow: doc.handStyle == .hollow, secondColor: accent, hourFill: digitColor)

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        if doc.showBattery { DialGFX.drawSprite(battCtxs[preview.batteryIndex], into: comp, x: 108, y: 12) }
        if doc.showWeekday { DialGFX.drawSprite(wkCtxs[preview.weekday % 7], into: comp, x: doc.showDate ? 90 : 102, y: 76) }
        if doc.showDate {
            let dx: CGFloat = doc.showWeekday ? 128 : 110
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[0]], into: comp, x: dx, y: 76)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[1]], into: comp, x: dx + 10, y: 76)
        }
        if doc.showCalories { drawCenteredDigits(preview.digits(of: preview.calories), sprites: statCtxs, into: comp, centerX: 72, y: 130, digitW: 10) }
        if doc.showHeartRate { drawCenteredDigits(preview.digits(of: preview.heartRate), sprites: statCtxs, into: comp, centerX: 168, y: 130, digitW: 10) }
        if doc.showSteps { drawCenteredDigits(preview.digits(of: preview.steps), sprites: statCtxs, into: comp, centerX: 120, y: 182, digitW: 10) }
        DialGFX.drawRotatedSprite(hourCtx, into: comp, x: 111, y: 72, pivotX: 9, pivotY: 68, degrees: preview.hourAngleDeg)
        DialGFX.drawRotatedSprite(minCtx, into: comp, x: 112, y: 36, pivotX: 8, pivotY: 104, degrees: preview.minuteAngleDeg)
        DialGFX.drawRotatedSprite(secCtx, into: comp, x: 116, y: 36, pivotX: 4, pivotY: 104, degrees: 180)

        var layers: [DialLayer] = [.background(LVGLImage.from(context: bg, hasAlpha: false))]
        if doc.showBattery { layers.append(.slot(kind: .batteryIcon, x: 108, y: 12, images: battImgs)) }
        if doc.showWeekday { layers.append(.slot(kind: .weekday, x: doc.showDate ? 90 : 102, y: 76, images: wkImgs)) }
        if doc.showDate {
            let dx = doc.showWeekday ? 128 : 110
            layers.append(.slot(kind: .dayTens, x: dx, y: 76, images: dayImgs))
            layers.append(.slot(kind: .dayOnes, x: dx + 10, y: 76, images: dayImgs))
        }
        if doc.showCalories { layers.append(.counter(kind: .calories, x: 52, y: 130, boxW: 40, boxH: 16, digits: 4, align: 1, spacing: 0, images: statImgs)) }
        if doc.showHeartRate { layers.append(.counter(kind: .heartRate, x: 153, y: 130, boxW: 30, boxH: 16, digits: 3, align: 1, spacing: 0, images: statImgs)) }
        if doc.showSteps { layers.append(.counter(kind: .steps, x: 95, y: 182, boxW: 50, boxH: 16, digits: 5, align: 1, spacing: 0, images: statImgs)) }
        layers.append(.hand(kind: .hour, x: 111, y: 72, pivotX: 9, pivotY: 68, image: LVGLImage.from(context: hourCtx, hasAlpha: true)))
        layers.append(.hand(kind: .minute, x: 112, y: 36, pivotX: 8, pivotY: 104, image: LVGLImage.from(context: minCtx, hasAlpha: true)))
        layers.append(.hand(kind: .second, x: 116, y: 36, pivotX: 4, pivotY: 104, image: LVGLImage.from(context: secCtx, hasAlpha: true)))

        let bin = DialBinary.build(dialID: "9990007000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "apple_chronograph", binary: bin, preview: comp)
    }

    // MARK: - 7. Apple Watch Activity Digital (Activity Rings + Big Right-Aligned Digital)

    public static func buildActivityDigital(doc: DialDocument = DialDocument.presets[6], preview: DialPreviewState = .default) -> GeneratedDial {
        let w = 240, h = 280
        let accent = doc.accent.cgColor
        let digitColor = doc.digitColor.cgColor
        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawPhotoBackground(into: bg, doc: doc, width: w, height: h)

        // Activity Rings motif on the left
        let rcx: CGFloat = 56, rcy: CGFloat = 114
        let rings: [(r: CGFloat, color: CGColor, sweep: CGFloat)] = [
            (36, CGColor(red: 0.98, green: 0.14, blue: 0.35, alpha: 1.0), 0.80),
            (25, accent, 0.72),
            (14, CGColor(red: 0.08, green: 0.84, blue: 0.98, alpha: 1.0), 0.88),
        ]
        for ring in rings {
            bg.beginPath()
            bg.addArc(center: CGPoint(x: rcx, y: rcy), radius: ring.r, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            bg.setStrokeColor(ring.color.copy(alpha: 0.22) ?? ring.color)
            bg.setLineWidth(7.5)
            bg.strokePath()
            bg.beginPath()
            bg.addArc(center: CGPoint(x: rcx, y: rcy), radius: ring.r, startAngle: -.pi / 2, endAngle: -.pi / 2 + .pi * 2 * ring.sweep, clockwise: false)
            bg.setStrokeColor(ring.color)
            bg.setLineCap(.round)
            bg.setLineWidth(7.5)
            bg.strokePath()
        }

        // Right-aligned digital time colon
        bg.setFillColor(accent)
        bg.fillEllipse(in: CGRect(x: 162, y: 102, width: 6, height: 6))
        bg.fillEllipse(in: CGRect(x: 162, y: 122, width: 6, height: 6))

        // Bottom live stats rows
        let rowFont = DialGFX.systemFont(size: 13, weight: .bold, design: .rounded)
        if doc.showSteps {
            let l = DialGFX.renderText(label("STEPS"), width: 54, height: 18, font: rowFont, color: accent)
            DialGFX.drawSprite(l, into: bg, x: 20, y: 176)
        }
        if doc.showCalories {
            let l = DialGFX.renderText("KCAL", width: 54, height: 18, font: rowFont, color: CGColor(red: 0.98, green: 0.14, blue: 0.35, alpha: 1.0))
            DialGFX.drawSprite(l, into: bg, x: 20, y: 206)
        }
        if doc.showHeartRate {
            let l = DialGFX.renderText("BPM", width: 54, height: 18, font: rowFont, color: CGColor(red: 0.08, green: 0.84, blue: 0.98, alpha: 1.0))
            DialGFX.drawSprite(l, into: bg, x: 20, y: 236)
        }

        let timeFont = DialGFX.systemFont(size: 46, weight: .bold, design: .rounded)
        let timeCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 28, height: 52, font: timeFont, color: digitColor) }
        let timeImgs = timeCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let topFont = DialGFX.systemFont(size: 16, weight: .bold, design: .rounded)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 44, height: 20, font: topFont, color: accent) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: topFont, color: accent) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let battCtxs = DialGFX.renderBatteryIcons(width: 26, height: 12, accent: accent)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let statFont = DialGFX.systemFont(size: 18, weight: .bold, design: .rounded)
        let statCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: statFont, color: digitColor) }
        let statImgs = statCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        if doc.showWeekday { DialGFX.drawSprite(wkCtxs[preview.weekday % 7], into: comp, x: 20, y: 20) }
        if doc.showDate {
            let dx: CGFloat = doc.showWeekday ? 68 : 20
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[0]], into: comp, x: dx, y: 20)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[1]], into: comp, x: dx + 12, y: 20)
        }
        if doc.showBattery { DialGFX.drawSprite(battCtxs[preview.batteryIndex], into: comp, x: 194, y: 24) }

        DialGFX.drawSprite(timeCtxs[preview.hourDigits[0]], into: comp, x: 104, y: 88)
        DialGFX.drawSprite(timeCtxs[preview.hourDigits[1]], into: comp, x: 132, y: 88)
        DialGFX.drawSprite(timeCtxs[preview.minuteDigits[0]], into: comp, x: 170, y: 88)
        DialGFX.drawSprite(timeCtxs[preview.minuteDigits[1]], into: comp, x: 198, y: 88)

        if doc.showSteps {
            let ds = preview.digits(of: preview.steps)
            for (i, d) in ds.enumerated() { DialGFX.drawSprite(statCtxs[d], into: comp, x: CGFloat(220 - (ds.count - i) * 12), y: 175) }
        }
        if doc.showCalories {
            let ds = preview.digits(of: preview.calories)
            for (i, d) in ds.enumerated() { DialGFX.drawSprite(statCtxs[d], into: comp, x: CGFloat(220 - (ds.count - i) * 12), y: 205) }
        }
        if doc.showHeartRate {
            let ds = preview.digits(of: preview.heartRate)
            for (i, d) in ds.enumerated() { DialGFX.drawSprite(statCtxs[d], into: comp, x: CGFloat(220 - (ds.count - i) * 12), y: 235) }
        }

        var layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
            .slot(kind: .hourTens, x: 104, y: 88, images: Array(timeImgs.prefix(3))),
            .slot(kind: .hourOnes, x: 132, y: 88, images: timeImgs),
            .slot(kind: .minuteTens, x: 170, y: 88, images: Array(timeImgs.prefix(6))),
            .slot(kind: .minuteOnes, x: 198, y: 88, images: timeImgs),
        ]
        if doc.showWeekday { layers.append(.slot(kind: .weekday, x: 20, y: 20, images: wkImgs)) }
        if doc.showDate {
            let dx = doc.showWeekday ? 68 : 20
            layers.append(.slot(kind: .dayTens, x: dx, y: 20, images: dayImgs))
            layers.append(.slot(kind: .dayOnes, x: dx + 12, y: 20, images: dayImgs))
        }
        if doc.showBattery { layers.append(.slot(kind: .batteryIcon, x: 194, y: 24, images: battImgs)) }
        if doc.showSteps { layers.append(.counter(kind: .steps, x: 160, y: 175, boxW: 60, boxH: 20, digits: 5, align: 2, spacing: 0, images: statImgs)) }
        if doc.showCalories { layers.append(.counter(kind: .calories, x: 172, y: 205, boxW: 48, boxH: 20, digits: 4, align: 2, spacing: 0, images: statImgs)) }
        if doc.showHeartRate { layers.append(.counter(kind: .heartRate, x: 184, y: 235, boxW: 36, boxH: 20, digits: 3, align: 2, spacing: 0, images: statImgs)) }

        let bin = DialBinary.build(dialID: "9990008000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "apple_activity_digital", binary: bin, preview: comp)
    }

    // MARK: - 8. Minimalist Bauhaus (4 Cardinal Batons + Subtle Dots + Analog Hands)

    public static func buildMinimalist(doc: DialDocument = DialDocument.presets[7], preview: DialPreviewState = .default) -> GeneratedDial {
        let w = 240, h = 280
        let cx: CGFloat = 120, cy: CGFloat = 140
        let accent = doc.accent.cgColor
        let digitColor = doc.digitColor.cgColor

        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawPhotoBackground(into: bg, doc: doc, width: w, height: h)

        // 4 bold cardinal batons + 8 delicate hour dots
        let r: CGFloat = 102
        for i in 0..<12 {
            let angle = CGFloat(i) * (.pi / 6.0) - .pi / 2
            let dx = cos(angle), dy = sin(angle)
            if i % 3 == 0 {
                bg.beginPath()
                bg.move(to: CGPoint(x: cx + dx * (r - 18), y: cy + dy * (r - 18)))
                bg.addLine(to: CGPoint(x: cx + dx * r, y: cy + dy * r))
                bg.setStrokeColor(accent)
                bg.setLineWidth(4.0)
                bg.setLineCap(.round)
                bg.strokePath()
            } else {
                bg.setFillColor(accent.copy(alpha: 0.45) ?? accent)
                bg.fillEllipse(in: CGRect(x: cx + dx * (r - 6) - 2.5, y: cy + dy * (r - 6) - 2.5, width: 5, height: 5))
            }
        }

        let topFont = DialGFX.systemFont(size: 16, weight: .semibold, design: .rounded)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 44, height: 20, font: topFont, color: accent) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: topFont, color: accent) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let battCtxs = DialGFX.renderBatteryIcons(width: 24, height: 12, accent: accent)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let (hourCtx, minCtx, secCtx) = makeAnalogHands(hollow: doc.handStyle == .hollow, secondColor: accent, hourFill: digitColor)

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        if doc.showBattery { DialGFX.drawSprite(battCtxs[preview.batteryIndex], into: comp, x: 108, y: 12) }
        if doc.showWeekday { DialGFX.drawSprite(wkCtxs[preview.weekday % 7], into: comp, x: doc.showDate ? 86 : 98, y: 184) }
        if doc.showDate {
            let dx: CGFloat = doc.showWeekday ? 132 : 108
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[0]], into: comp, x: dx, y: 184)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[1]], into: comp, x: dx + 12, y: 184)
        }
        DialGFX.drawRotatedSprite(hourCtx, into: comp, x: 111, y: 72, pivotX: 9, pivotY: 68, degrees: preview.hourAngleDeg)
        DialGFX.drawRotatedSprite(minCtx, into: comp, x: 112, y: 36, pivotX: 8, pivotY: 104, degrees: preview.minuteAngleDeg)
        DialGFX.drawRotatedSprite(secCtx, into: comp, x: 116, y: 36, pivotX: 4, pivotY: 104, degrees: 180)

        var layers: [DialLayer] = [.background(LVGLImage.from(context: bg, hasAlpha: false))]
        if doc.showBattery { layers.append(.slot(kind: .batteryIcon, x: 108, y: 12, images: battImgs)) }
        if doc.showWeekday { layers.append(.slot(kind: .weekday, x: doc.showDate ? 86 : 98, y: 184, images: wkImgs)) }
        if doc.showDate {
            let dx = doc.showWeekday ? 132 : 108
            layers.append(.slot(kind: .dayTens, x: dx, y: 184, images: dayImgs))
            layers.append(.slot(kind: .dayOnes, x: dx + 12, y: 184, images: dayImgs))
        }
        layers.append(.hand(kind: .hour, x: 111, y: 72, pivotX: 9, pivotY: 68, image: LVGLImage.from(context: hourCtx, hasAlpha: true)))
        layers.append(.hand(kind: .minute, x: 112, y: 36, pivotX: 8, pivotY: 104, image: LVGLImage.from(context: minCtx, hasAlpha: true)))
        layers.append(.hand(kind: .second, x: 116, y: 36, pivotX: 4, pivotY: 104, image: LVGLImage.from(context: secCtx, hasAlpha: true)))

        let bin = DialBinary.build(dialID: "9990009000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "apple_minimalist", binary: bin, preview: comp)
    }

    // MARK: - 9. Samsung Galaxy Watch Info Board

    public static func buildGalaxyUltra(doc: DialDocument = DialDocument.presets[8], preview: DialPreviewState = .default) -> GeneratedDial {
        let w = 240, h = 280
        let accent = doc.accent.cgColor
        let digitColor = doc.digitColor.cgColor
        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawPhotoBackground(into: bg, doc: doc, width: w, height: h)

        // Galaxy-style subtle side arc / tick frame
        let pill = CGPath(roundedRect: CGRect(x: 10, y: 10, width: 220, height: 260), cornerWidth: 36, cornerHeight: 36, transform: nil)
        bg.addPath(pill)
        bg.setStrokeColor(accent.copy(alpha: 0.30) ?? accent)
        bg.setLineWidth(1.5)
        bg.strokePath()

        // Glowing accent divider under time
        bg.setFillColor(accent)
        let div = CGPath(roundedRect: CGRect(x: 44, y: 158, width: 152, height: 3), cornerWidth: 1.5, cornerHeight: 1.5, transform: nil)
        bg.addPath(div)
        bg.fillPath()

        // Colon
        bg.setFillColor(accent)
        bg.fillEllipse(in: CGRect(x: 117, y: 98, width: 6, height: 6))
        bg.fillEllipse(in: CGRect(x: 117, y: 120, width: 6, height: 6))

        // 3 Galaxy Info Tiles along the bottom
        let tileFont = DialGFX.systemFont(size: 10, weight: .bold, design: .default)
        let tileFill = CGColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 0.92)
        let tiles: [(visible: Bool, x: CGFloat, label: String)] = [
            (doc.showHeartRate, 16, "BPM"),
            (doc.showSteps,     87, label("STEPS")),
            (doc.showCalories, 158, "KCAL"),
        ]
        for t in tiles where t.visible {
            let r = CGPath(roundedRect: CGRect(x: t.x, y: 174, width: 66, height: 78), cornerWidth: 18, cornerHeight: 18, transform: nil)
            bg.addPath(r)
            bg.setFillColor(tileFill)
            bg.fillPath()
            bg.addPath(r)
            bg.setStrokeColor(accent.copy(alpha: 0.45) ?? accent)
            bg.setLineWidth(1.0)
            bg.strokePath()
            let l = DialGFX.renderText(t.label, width: 54, height: 14, font: tileFont, color: accent)
            DialGFX.drawSprite(l, into: bg, x: t.x + 6, y: 228)
        }

        let timeFont = DialGFX.systemFont(size: 62, weight: .semibold, design: .default)
        let hrCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 42, height: 68, font: timeFont, color: digitColor) }
        let hrImgs = hrCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let mnCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 42, height: 68, font: timeFont, color: accent) }
        let mnImgs = mnCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let topFont = DialGFX.systemFont(size: 15, weight: .semibold, design: .default)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 42, height: 20, font: topFont, color: accent) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: topFont, color: accent) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let battCtxs = DialGFX.renderBatteryIcons(width: 26, height: 12, accent: accent)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let statFont = DialGFX.systemFont(size: 15, weight: .bold, design: .default)
        let statCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 10, height: 18, font: statFont, color: digitColor) }
        let statImgs = statCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        if doc.showWeekday { DialGFX.drawSprite(wkCtxs[preview.weekday % 7], into: comp, x: 26, y: 28) }
        if doc.showDate {
            let dx: CGFloat = doc.showWeekday ? 72 : 26
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[0]], into: comp, x: dx, y: 28)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[1]], into: comp, x: dx + 12, y: 28)
        }
        if doc.showBattery { DialGFX.drawSprite(battCtxs[preview.batteryIndex], into: comp, x: 186, y: 32) }

        DialGFX.drawSprite(hrCtxs[preview.hourDigits[0]], into: comp, x: 24, y: 74)
        DialGFX.drawSprite(hrCtxs[preview.hourDigits[1]], into: comp, x: 68, y: 74)
        DialGFX.drawSprite(mnCtxs[preview.minuteDigits[0]], into: comp, x: 130, y: 74)
        DialGFX.drawSprite(mnCtxs[preview.minuteDigits[1]], into: comp, x: 174, y: 74)

        if doc.showHeartRate { drawCenteredDigits(preview.digits(of: preview.heartRate), sprites: statCtxs, into: comp, centerX: 49, y: 196, digitW: 10) }
        if doc.showSteps { drawCenteredDigits(preview.digits(of: preview.steps), sprites: statCtxs, into: comp, centerX: 120, y: 196, digitW: 10) }
        if doc.showCalories { drawCenteredDigits(preview.digits(of: preview.calories), sprites: statCtxs, into: comp, centerX: 191, y: 196, digitW: 10) }

        var layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
            .slot(kind: .hourTens, x: 24, y: 74, images: Array(hrImgs.prefix(3))),
            .slot(kind: .hourOnes, x: 68, y: 74, images: hrImgs),
            .slot(kind: .minuteTens, x: 130, y: 74, images: Array(mnImgs.prefix(6))),
            .slot(kind: .minuteOnes, x: 174, y: 74, images: mnImgs),
        ]
        if doc.showWeekday { layers.append(.slot(kind: .weekday, x: 26, y: 28, images: wkImgs)) }
        if doc.showDate {
            let dx = doc.showWeekday ? 72 : 26
            layers.append(.slot(kind: .dayTens, x: dx, y: 28, images: dayImgs))
            layers.append(.slot(kind: .dayOnes, x: dx + 12, y: 28, images: dayImgs))
        }
        if doc.showBattery { layers.append(.slot(kind: .batteryIcon, x: 186, y: 32, images: battImgs)) }
        if doc.showHeartRate { layers.append(.counter(kind: .heartRate, x: 29, y: 196, boxW: 40, boxH: 18, digits: 3, align: 1, spacing: 0, images: statImgs)) }
        if doc.showSteps { layers.append(.counter(kind: .steps, x: 95, y: 196, boxW: 50, boxH: 18, digits: 5, align: 1, spacing: 0, images: statImgs)) }
        if doc.showCalories { layers.append(.counter(kind: .calories, x: 171, y: 196, boxW: 40, boxH: 18, digits: 4, align: 1, spacing: 0, images: statImgs)) }

        let bin = DialBinary.build(dialID: "9990010000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "galaxy_info", binary: bin, preview: comp)
    }

    // MARK: - 10. Google Pixel Watch Concentric

    public static func buildPixelConcentric(doc: DialDocument = DialDocument.presets[9], preview: DialPreviewState = .default) -> GeneratedDial {
        let w = 240, h = 280
        let cx: CGFloat = 120, cy: CGFloat = 140
        let accent = doc.accent.cgColor
        let digitColor = doc.digitColor.cgColor
        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawPhotoBackground(into: bg, doc: doc, width: w, height: h)

        // Concentric rings (Pixel Watch signature motif)
        for (r, alpha) in [(CGFloat(106), 0.25), (CGFloat(84), 0.35), (CGFloat(62), 0.20)] {
            bg.setStrokeColor(accent.copy(alpha: alpha) ?? accent)
            bg.setLineWidth(1.5)
            bg.strokeEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
        }
        // 60 radial minute ticks along outer ring
        for i in 0..<60 {
            let angle = CGFloat(i) * (.pi * 2.0 / 60.0) - .pi / 2
            let isMajor = (i % 5 == 0)
            let r1: CGFloat = isMajor ? 96 : 101
            let r2: CGFloat = 106
            bg.beginPath()
            bg.move(to: CGPoint(x: cx + cos(angle) * r1, y: cy + sin(angle) * r1))
            bg.addLine(to: CGPoint(x: cx + cos(angle) * r2, y: cy + sin(angle) * r2))
            bg.setStrokeColor(isMajor ? accent : CGColor(red: 0.45, green: 0.50, blue: 0.48, alpha: 0.55))
            bg.setLineWidth(isMajor ? 2.4 : 1.0)
            bg.setLineCap(.round)
            bg.strokePath()
        }

        // Pixel Concentric horizontal time capsule
        let capRect = CGRect(x: 20, y: 102, width: 200, height: 76)
        let capPath = CGPath(roundedRect: capRect, cornerWidth: 38, cornerHeight: 38, transform: nil)
        bg.addPath(capPath)
        bg.setFillColor(CGColor(red: 0.04, green: 0.05, blue: 0.05, alpha: 0.94))
        bg.fillPath()
        bg.addPath(capPath)
        bg.setStrokeColor(accent)
        bg.setLineWidth(2.4)
        bg.strokePath()

        // Colon inside capsule
        bg.setFillColor(accent)
        bg.fillEllipse(in: CGRect(x: 117, y: 126, width: 6, height: 6))
        bg.fillEllipse(in: CGRect(x: 117, y: 146, width: 6, height: 6))

        // Bottom minimal stat strip labels
        let tinyFont = DialGFX.systemFont(size: 10, weight: .semibold, design: .rounded)
        if doc.showHeartRate {
            let l = DialGFX.renderText("BPM", width: 32, height: 14, font: tinyFont, color: accent)
            DialGFX.drawSprite(l, into: bg, x: 34, y: 244)
        }
        if doc.showSteps {
            let l = DialGFX.renderText(label("STEPS"), width: 42, height: 14, font: tinyFont, color: accent)
            DialGFX.drawSprite(l, into: bg, x: 99, y: 244)
        }
        if doc.showCalories {
            let l = DialGFX.renderText("KCAL", width: 36, height: 14, font: tinyFont, color: accent)
            DialGFX.drawSprite(l, into: bg, x: 170, y: 244)
        }

        let timeFont = DialGFX.systemFont(size: 50, weight: .bold, design: .rounded)
        let timeCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 34, height: 56, font: timeFont, color: digitColor) }
        let timeImgs = timeCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let topFont = DialGFX.systemFont(size: 15, weight: .semibold, design: .rounded)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 42, height: 20, font: topFont, color: accent) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: topFont, color: accent) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let battCtxs = DialGFX.renderBatteryIcons(width: 24, height: 12, accent: accent)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let statFont = DialGFX.systemFont(size: 14, weight: .bold, design: .rounded)
        let statCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 10, height: 16, font: statFont, color: digitColor) }
        let statImgs = statCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        if doc.showBattery { DialGFX.drawSprite(battCtxs[preview.batteryIndex], into: comp, x: 108, y: 12) }
        if doc.showWeekday { DialGFX.drawSprite(wkCtxs[preview.weekday % 7], into: comp, x: doc.showDate ? 86 : 99, y: 66) }
        if doc.showDate {
            let dx: CGFloat = doc.showWeekday ? 130 : 108
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[0]], into: comp, x: dx, y: 66)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[1]], into: comp, x: dx + 12, y: 66)
        }

        DialGFX.drawSprite(timeCtxs[preview.hourDigits[0]], into: comp, x: 38, y: 112)
        DialGFX.drawSprite(timeCtxs[preview.hourDigits[1]], into: comp, x: 74, y: 112)
        DialGFX.drawSprite(timeCtxs[preview.minuteDigits[0]], into: comp, x: 132, y: 112)
        DialGFX.drawSprite(timeCtxs[preview.minuteDigits[1]], into: comp, x: 168, y: 112)

        if doc.showHeartRate { drawCenteredDigits(preview.digits(of: preview.heartRate), sprites: statCtxs, into: comp, centerX: 50, y: 224, digitW: 10) }
        if doc.showSteps { drawCenteredDigits(preview.digits(of: preview.steps), sprites: statCtxs, into: comp, centerX: 120, y: 224, digitW: 10) }
        if doc.showCalories { drawCenteredDigits(preview.digits(of: preview.calories), sprites: statCtxs, into: comp, centerX: 188, y: 224, digitW: 10) }

        var layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
            .slot(kind: .hourTens, x: 38, y: 112, images: Array(timeImgs.prefix(3))),
            .slot(kind: .hourOnes, x: 74, y: 112, images: timeImgs),
            .slot(kind: .minuteTens, x: 132, y: 112, images: Array(timeImgs.prefix(6))),
            .slot(kind: .minuteOnes, x: 168, y: 112, images: timeImgs),
        ]
        if doc.showBattery { layers.append(.slot(kind: .batteryIcon, x: 108, y: 12, images: battImgs)) }
        if doc.showWeekday { layers.append(.slot(kind: .weekday, x: doc.showDate ? 86 : 99, y: 66, images: wkImgs)) }
        if doc.showDate {
            let dx = doc.showWeekday ? 130 : 108
            layers.append(.slot(kind: .dayTens, x: dx, y: 66, images: dayImgs))
            layers.append(.slot(kind: .dayOnes, x: dx + 12, y: 66, images: dayImgs))
        }
        if doc.showHeartRate { layers.append(.counter(kind: .heartRate, x: 30, y: 224, boxW: 40, boxH: 16, digits: 3, align: 1, spacing: 0, images: statImgs)) }
        if doc.showSteps { layers.append(.counter(kind: .steps, x: 95, y: 224, boxW: 50, boxH: 16, digits: 5, align: 1, spacing: 0, images: statImgs)) }
        if doc.showCalories { layers.append(.counter(kind: .calories, x: 168, y: 224, boxW: 40, boxH: 16, digits: 4, align: 1, spacing: 0, images: statImgs)) }

        let bin = DialBinary.build(dialID: "9990011000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "pixel_concentric", binary: bin, preview: comp)
    }

    // MARK: - 11. Garmin Tactical Sport Data-Field

    public static func buildGarminSport(doc: DialDocument = DialDocument.presets[10], preview: DialPreviewState = .default) -> GeneratedDial {
        let w = 240, h = 280
        let accent = doc.accent.cgColor
        let digitColor = doc.digitColor.cgColor
        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawPhotoBackground(into: bg, doc: doc, width: w, height: h)

        // Tactical horizontal accent header & footer bars
        bg.setFillColor(accent)
        bg.fill(CGRect(x: 12, y: 54, width: 216, height: 3))
        bg.fill(CGRect(x: 12, y: 168, width: 216, height: 3))

        // Vertical dividers in lower data field
        bg.setFillColor(CGColor(red: 0.25, green: 0.28, blue: 0.32, alpha: 0.9))
        bg.fill(CGRect(x: 84, y: 180, width: 1.5, height: 76))
        bg.fill(CGRect(x: 156, y: 180, width: 1.5, height: 76))

        // Bold square colon
        bg.setFillColor(accent)
        bg.fill(CGRect(x: 116, y: 94, width: 8, height: 8))
        bg.fill(CGRect(x: 116, y: 122, width: 8, height: 8))

        let lblFont = DialGFX.systemFont(size: 11, weight: .heavy, design: .monospaced)
        if doc.showHeartRate {
            let l = DialGFX.renderText(label("HR"), width: 48, height: 14, font: lblFont, color: accent)
            DialGFX.drawSprite(l, into: bg, x: 24, y: 184)
        }
        if doc.showSteps {
            let l = DialGFX.renderText(label("STEPS"), width: 54, height: 14, font: lblFont, color: accent)
            DialGFX.drawSprite(l, into: bg, x: 93, y: 184)
        }
        if doc.showCalories {
            let l = DialGFX.renderText("KCAL", width: 48, height: 14, font: lblFont, color: accent)
            DialGFX.drawSprite(l, into: bg, x: 168, y: 184)
        }

        let timeFont = DialGFX.systemFont(size: 62, weight: .heavy, design: .monospaced)
        let timeCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 44, height: 72, font: timeFont, color: digitColor) }
        let timeImgs = timeCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let topFont = DialGFX.systemFont(size: 16, weight: .bold, design: .monospaced)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 42, height: 20, font: topFont, color: accent) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: topFont, color: accent) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let battCtxs = DialGFX.renderBatteryIcons(width: 28, height: 14, accent: accent)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let statFont = DialGFX.systemFont(size: 16, weight: .bold, design: .monospaced)
        let statCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: statFont, color: digitColor) }
        let statImgs = statCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        if doc.showWeekday { DialGFX.drawSprite(wkCtxs[preview.weekday % 7], into: comp, x: 18, y: 22) }
        if doc.showDate {
            let dx: CGFloat = doc.showWeekday ? 66 : 18
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[0]], into: comp, x: dx, y: 22)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[1]], into: comp, x: dx + 12, y: 22)
        }
        if doc.showBattery { DialGFX.drawSprite(battCtxs[preview.batteryIndex], into: comp, x: 194, y: 26) }

        DialGFX.drawSprite(timeCtxs[preview.hourDigits[0]], into: comp, x: 20, y: 76)
        DialGFX.drawSprite(timeCtxs[preview.hourDigits[1]], into: comp, x: 66, y: 76)
        DialGFX.drawSprite(timeCtxs[preview.minuteDigits[0]], into: comp, x: 130, y: 76)
        DialGFX.drawSprite(timeCtxs[preview.minuteDigits[1]], into: comp, x: 176, y: 76)

        if doc.showHeartRate { drawCenteredDigits(preview.digits(of: preview.heartRate), sprites: statCtxs, into: comp, centerX: 48, y: 214, digitW: 12) }
        if doc.showSteps { drawCenteredDigits(preview.digits(of: preview.steps), sprites: statCtxs, into: comp, centerX: 120, y: 214, digitW: 12) }
        if doc.showCalories { drawCenteredDigits(preview.digits(of: preview.calories), sprites: statCtxs, into: comp, centerX: 192, y: 214, digitW: 12) }

        var layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
            .slot(kind: .hourTens, x: 20, y: 76, images: Array(timeImgs.prefix(3))),
            .slot(kind: .hourOnes, x: 66, y: 76, images: timeImgs),
            .slot(kind: .minuteTens, x: 130, y: 76, images: Array(timeImgs.prefix(6))),
            .slot(kind: .minuteOnes, x: 176, y: 76, images: timeImgs),
        ]
        if doc.showWeekday { layers.append(.slot(kind: .weekday, x: 18, y: 22, images: wkImgs)) }
        if doc.showDate {
            let dx = doc.showWeekday ? 66 : 18
            layers.append(.slot(kind: .dayTens, x: dx, y: 22, images: dayImgs))
            layers.append(.slot(kind: .dayOnes, x: dx + 12, y: 22, images: dayImgs))
        }
        if doc.showBattery { layers.append(.slot(kind: .batteryIcon, x: 194, y: 26, images: battImgs)) }
        if doc.showHeartRate { layers.append(.counter(kind: .heartRate, x: 24, y: 214, boxW: 48, boxH: 20, digits: 3, align: 1, spacing: 0, images: statImgs)) }
        if doc.showSteps { layers.append(.counter(kind: .steps, x: 90, y: 214, boxW: 60, boxH: 20, digits: 5, align: 1, spacing: 0, images: statImgs)) }
        if doc.showCalories { layers.append(.counter(kind: .calories, x: 168, y: 214, boxW: 48, boxH: 20, digits: 4, align: 1, spacing: 0, images: statImgs)) }

        let bin = DialBinary.build(dialID: "9990012000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "garmin_sport", binary: bin, preview: comp)
    }

    // MARK: - 12. Retro Digital (Casio / G-Shock Inspired LCD Frame)

    public static func buildRetroDigital(doc: DialDocument = DialDocument.presets[11], preview: DialPreviewState = .default) -> GeneratedDial {
        let w = 240, h = 280
        let accent = doc.accent.cgColor
        let digitColor = doc.digitColor.cgColor
        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        drawPhotoBackground(into: bg, doc: doc, width: w, height: h)

        // Outer retro double-bezel frame
        let outer = CGPath(roundedRect: CGRect(x: 10, y: 12, width: 220, height: 256), cornerWidth: 24, cornerHeight: 24, transform: nil)
        bg.addPath(outer)
        bg.setStrokeColor(accent.copy(alpha: 0.65) ?? accent)
        bg.setLineWidth(2.0)
        bg.strokePath()

        let inner = CGPath(roundedRect: CGRect(x: 18, y: 22, width: 204, height: 236), cornerWidth: 16, cornerHeight: 16, transform: nil)
        bg.addPath(inner)
        bg.setFillColor(CGColor(red: 0.04, green: 0.07, blue: 0.06, alpha: 0.85))
        bg.fillPath()
        bg.addPath(inner)
        bg.setStrokeColor(accent.copy(alpha: 0.25) ?? accent)
        bg.setLineWidth(1.0)
        bg.strokePath()

        // Inner horizontal LCD rules
        bg.setFillColor(accent.copy(alpha: 0.45) ?? accent)
        bg.fill(CGRect(x: 26, y: 64, width: 188, height: 1.5))
        bg.fill(CGRect(x: 26, y: 176, width: 188, height: 1.5))

        // Square retro colon
        bg.setFillColor(accent)
        bg.fill(CGRect(x: 117, y: 104, width: 6, height: 6))
        bg.fill(CGRect(x: 117, y: 128, width: 6, height: 6))

        let tagFont = DialGFX.systemFont(size: 10, weight: .bold, design: .monospaced)
        let hdr = DialGFX.renderText("APEX · CHRONO", width: 110, height: 14, font: tagFont, color: accent.copy(alpha: 0.75) ?? accent)
        DialGFX.drawSprite(hdr, into: bg, x: 65, y: 154)

        if doc.showHeartRate {
            let l = DialGFX.renderText("BPM", width: 34, height: 14, font: tagFont, color: accent)
            DialGFX.drawSprite(l, into: bg, x: 36, y: 228)
        }
        if doc.showSteps {
            let l = DialGFX.renderText(label("STP"), width: 34, height: 14, font: tagFont, color: accent)
            DialGFX.drawSprite(l, into: bg, x: 103, y: 228)
        }
        if doc.showCalories {
            let l = DialGFX.renderText("CAL", width: 34, height: 14, font: tagFont, color: accent)
            DialGFX.drawSprite(l, into: bg, x: 170, y: 228)
        }

        let timeFont = DialGFX.systemFont(size: 56, weight: .bold, design: .monospaced)
        let timeCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 40, height: 64, font: timeFont, color: digitColor) }
        let timeImgs = timeCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let topFont = DialGFX.systemFont(size: 15, weight: .bold, design: .monospaced)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 40, height: 20, font: topFont, color: accent) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: topFont, color: accent) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }
        let battCtxs = DialGFX.renderBatteryIcons(width: 24, height: 12, accent: accent)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let statFont = DialGFX.systemFont(size: 14, weight: .bold, design: .monospaced)
        let statCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 10, height: 18, font: statFont, color: digitColor) }
        let statImgs = statCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        if doc.showWeekday { DialGFX.drawSprite(wkCtxs[preview.weekday % 7], into: comp, x: 30, y: 34) }
        if doc.showDate {
            let dx: CGFloat = doc.showWeekday ? 74 : 30
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[0]], into: comp, x: dx, y: 34)
            DialGFX.drawSprite(dayCtxs[preview.dayDigits[1]], into: comp, x: dx + 12, y: 34)
        }
        if doc.showBattery { DialGFX.drawSprite(battCtxs[preview.batteryIndex], into: comp, x: 186, y: 38) }

        DialGFX.drawSprite(timeCtxs[preview.hourDigits[0]], into: comp, x: 28, y: 82)
        DialGFX.drawSprite(timeCtxs[preview.hourDigits[1]], into: comp, x: 70, y: 82)
        DialGFX.drawSprite(timeCtxs[preview.minuteDigits[0]], into: comp, x: 130, y: 82)
        DialGFX.drawSprite(timeCtxs[preview.minuteDigits[1]], into: comp, x: 172, y: 82)

        if doc.showHeartRate { drawCenteredDigits(preview.digits(of: preview.heartRate), sprites: statCtxs, into: comp, centerX: 53, y: 196, digitW: 10) }
        if doc.showSteps { drawCenteredDigits(preview.digits(of: preview.steps), sprites: statCtxs, into: comp, centerX: 120, y: 196, digitW: 10) }
        if doc.showCalories { drawCenteredDigits(preview.digits(of: preview.calories), sprites: statCtxs, into: comp, centerX: 187, y: 196, digitW: 10) }

        var layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
            .slot(kind: .hourTens, x: 28, y: 82, images: Array(timeImgs.prefix(3))),
            .slot(kind: .hourOnes, x: 70, y: 82, images: timeImgs),
            .slot(kind: .minuteTens, x: 130, y: 82, images: Array(timeImgs.prefix(6))),
            .slot(kind: .minuteOnes, x: 172, y: 82, images: timeImgs),
        ]
        if doc.showWeekday { layers.append(.slot(kind: .weekday, x: 30, y: 34, images: wkImgs)) }
        if doc.showDate {
            let dx = doc.showWeekday ? 74 : 30
            layers.append(.slot(kind: .dayTens, x: dx, y: 34, images: dayImgs))
            layers.append(.slot(kind: .dayOnes, x: dx + 12, y: 34, images: dayImgs))
        }
        if doc.showBattery { layers.append(.slot(kind: .batteryIcon, x: 186, y: 38, images: battImgs)) }
        if doc.showHeartRate { layers.append(.counter(kind: .heartRate, x: 33, y: 196, boxW: 40, boxH: 18, digits: 3, align: 1, spacing: 0, images: statImgs)) }
        if doc.showSteps { layers.append(.counter(kind: .steps, x: 95, y: 196, boxW: 50, boxH: 18, digits: 5, align: 1, spacing: 0, images: statImgs)) }
        if doc.showCalories { layers.append(.counter(kind: .calories, x: 167, y: 196, boxW: 40, boxH: 18, digits: 4, align: 1, spacing: 0, images: statImgs)) }

        let bin = DialBinary.build(dialID: "9990013000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "retro_digital", binary: bin, preview: comp)
    }

    // MARK: - Shared Analog Hands Helper

    private static func makeAnalogHands(hollow: Bool, secondColor: CGColor, hourFill: CGColor) -> (CGContext, CGContext, CGContext) {
        let white = CGColor(red: 1, green: 1, blue: 1, alpha: 1)
        let black = CGColor(red: 0, green: 0, blue: 0, alpha: 1)

        // Hour hand: 18x78, pivot (9, 68)
        let hourCtx = DialGFX.makeContext(width: 18, height: 78)
        hourCtx.clear(CGRect(x: 0, y: 0, width: 18, height: 78))
        hourCtx.setFillColor(white)
        hourCtx.fill(CGRect(x: 8, y: 50, width: 2, height: 18))
        let hBlade = CGPath(roundedRect: CGRect(x: 4.5, y: 4.5, width: 9, height: 47), cornerWidth: 4.5, cornerHeight: 4.5, transform: nil)
        hourCtx.addPath(hBlade)
        hourCtx.setFillColor(hollow ? black : hourFill)
        hourCtx.fillPath()
        if hollow {
            hourCtx.addPath(hBlade)
            hourCtx.setStrokeColor(white)
            hourCtx.setLineWidth(2.4)
            hourCtx.strokePath()
        }
        hourCtx.setFillColor(black)
        hourCtx.fillEllipse(in: CGRect(x: 5, y: 64, width: 8, height: 8))
        hourCtx.setStrokeColor(white)
        hourCtx.setLineWidth(1.8)
        hourCtx.strokeEllipse(in: CGRect(x: 5, y: 64, width: 8, height: 8))

        // Minute hand: 16x114, pivot (8, 104)
        let minCtx = DialGFX.makeContext(width: 16, height: 114)
        minCtx.clear(CGRect(x: 0, y: 0, width: 16, height: 114))
        minCtx.setFillColor(white)
        minCtx.fill(CGRect(x: 7, y: 86, width: 2, height: 18))
        let mBlade = CGPath(roundedRect: CGRect(x: 4, y: 4, width: 8, height: 84), cornerWidth: 4, cornerHeight: 4, transform: nil)
        minCtx.addPath(mBlade)
        minCtx.setFillColor(hollow ? black : white)
        minCtx.fillPath()
        if hollow {
            minCtx.addPath(mBlade)
            minCtx.setStrokeColor(white)
            minCtx.setLineWidth(2.4)
            minCtx.strokePath()
        }
        minCtx.setFillColor(black)
        minCtx.fillEllipse(in: CGRect(x: 4, y: 100, width: 8, height: 8))
        minCtx.setStrokeColor(white)
        minCtx.setLineWidth(1.8)
        minCtx.strokeEllipse(in: CGRect(x: 4, y: 100, width: 8, height: 8))

        // Second hand: 8x128, pivot (4, 104), pixel-aligned 2px shaft
        let secCtx = DialGFX.makeContext(width: 8, height: 128)
        secCtx.clear(CGRect(x: 0, y: 0, width: 8, height: 128))
        secCtx.saveGState()
        secCtx.setShouldAntialias(false)
        secCtx.setFillColor(secondColor)
        secCtx.fill(CGRect(x: 3, y: 4, width: 2, height: 118))
        secCtx.restoreGState()
        secCtx.setFillColor(black)
        secCtx.fillEllipse(in: CGRect(x: 1, y: 101, width: 6, height: 6))
        secCtx.setStrokeColor(white)
        secCtx.setLineWidth(1.4)
        secCtx.strokeEllipse(in: CGRect(x: 1, y: 101, width: 6, height: 6))

        return (hourCtx, minCtx, secCtx)
    }
}
