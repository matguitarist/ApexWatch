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
    private static let weekdays = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    private static let months   = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]

    public static func buildAll() -> [GeneratedDial] {
        [buildModular(), buildUltra(), buildCalifornia(), buildMeridian()]
    }

    // MARK: - 1. Apple Watch Modular (Live Date, Weekday, Battery, HR, Steps, Calories)

    public static func buildModular() -> GeneratedDial {
        let w = 240, h = 280
        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))

        // Subtle OLED bezel
        let bezel = CGPath(roundedRect: CGRect(x: 4, y: 4, width: 232, height: 272), cornerWidth: 32, cornerHeight: 32, transform: nil)
        bg.addPath(bezel)
        bg.setStrokeColor(CGColor(red: 0.16, green: 0.18, blue: 0.22, alpha: 0.7))
        bg.setLineWidth(1.2)
        bg.strokePath()

        // Time colon dots
        bg.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.9))
        bg.fillEllipse(in: CGRect(x: 116, y: 92, width: 8, height: 8))
        bg.fillEllipse(in: CGRect(x: 116, y: 120, width: 8, height: 8))

        // Divider bar
        bg.setFillColor(CGColor(red: 0.18, green: 0.20, blue: 0.24, alpha: 0.8))
        bg.fill(CGRect(x: 16, y: 168, width: 208, height: 1))

        // 3 Modular complication cards at bottom (HR, Steps, Calories)
        let cardY: CGFloat = 180
        let cardH: CGFloat = 78
        let cardW: CGFloat = 66
        let cardXs: [CGFloat] = [14, 87, 160]
        let cardLabels = ["BPM", "STEPS", "KCAL"]
        let cardColors: [CGColor] = [
            CGColor(red: 1.0, green: 0.22, blue: 0.37, alpha: 1.0), // Pink/Red HR
            CGColor(red: 0.20, green: 0.84, blue: 0.29, alpha: 1.0), // Green Steps
            CGColor(red: 1.0, green: 0.58, blue: 0.0, alpha: 1.0),   // Orange Calories
        ]
        let labelFont = DialGFX.systemFont(size: 11, weight: .bold, design: .rounded)
        for i in 0..<3 {
            let rect = CGRect(x: cardXs[i], y: cardY, width: cardW, height: cardH)
            let path = CGPath(roundedRect: rect, cornerWidth: 14, cornerHeight: 14, transform: nil)
            bg.addPath(path)
            bg.setFillColor(CGColor(red: 0.09, green: 0.10, blue: 0.12, alpha: 1.0))
            bg.fillPath()

            // Colored accent bar at top of each card
            let bar = CGPath(roundedRect: CGRect(x: cardXs[i] + 18, y: cardY + 9, width: 30, height: 3.5), cornerWidth: 1.75, cornerHeight: 1.75, transform: nil)
            bg.addPath(bar)
            bg.setFillColor(cardColors[i])
            bg.fillPath()

            // Label at bottom of each card
            let lbl = DialGFX.renderText(cardLabels[i], width: 56, height: 16, font: labelFont, color: cardColors[i])
            DialGFX.drawSprite(lbl, into: bg, x: cardXs[i] + 5, y: cardY + 52)
        }

        // Sprites
        let timeFont = DialGFX.systemFont(size: 64, weight: .bold, design: .rounded)
        let timeCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 44, height: 68, font: timeFont, color: CGColor(red: 1, green: 1, blue: 1, alpha: 1)) }
        let timeImgs = timeCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let dateFont = DialGFX.systemFont(size: 18, weight: .semibold, design: .rounded)
        let wkColor = CGColor(red: 1.0, green: 0.27, blue: 0.23, alpha: 1.0)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 48, height: 22, font: dateFont, color: wkColor) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 22, font: dateFont, color: CGColor(red: 1, green: 1, blue: 1, alpha: 1)) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let ampmFont = DialGFX.systemFont(size: 12, weight: .bold, design: .rounded)
        let ampmCtxs = ["AM", "PM"].map { DialGFX.renderText($0, width: 28, height: 16, font: ampmFont, color: CGColor(red: 0.65, green: 0.70, blue: 0.78, alpha: 1)) }
        let ampmImgs = ampmCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let battCtxs = DialGFX.renderBatteryIcons(width: 28, height: 14)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let statFont = DialGFX.systemFont(size: 16, weight: .bold, design: .rounded)
        let statCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: statFont, color: CGColor(red: 1, green: 1, blue: 1, alpha: 1)) }
        let statImgs = statCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        // Composite preview (MON 14, 10:09 AM, 85% batt, 72 BPM, 6420 steps, 380 kcal)
        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        DialGFX.drawSprite(wkCtxs[1], into: comp, x: 20, y: 24)
        DialGFX.drawSprite(dayCtxs[1], into: comp, x: 72, y: 24)
        DialGFX.drawSprite(dayCtxs[4], into: comp, x: 84, y: 24)
        DialGFX.drawSprite(battCtxs[4], into: comp, x: 192, y: 28)
        DialGFX.drawSprite(ampmCtxs[0], into: comp, x: 192, y: 50)

        DialGFX.drawSprite(timeCtxs[1], into: comp, x: 20, y: 74)
        DialGFX.drawSprite(timeCtxs[0], into: comp, x: 66, y: 74)
        DialGFX.drawSprite(timeCtxs[0], into: comp, x: 130, y: 74)
        DialGFX.drawSprite(timeCtxs[9], into: comp, x: 176, y: 74)

        // Sample complication numbers in preview
        for (i, d) in [7, 2].enumerated() { DialGFX.drawSprite(statCtxs[d], into: comp, x: CGFloat(36 + i * 11), y: 204) }
        for (i, d) in [6, 4, 2, 0].enumerated() { DialGFX.drawSprite(statCtxs[d], into: comp, x: CGFloat(98 + i * 11), y: 204) }
        for (i, d) in [3, 8, 0].enumerated() { DialGFX.drawSprite(statCtxs[d], into: comp, x: CGFloat(176 + i * 11), y: 204) }

        let layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
            .slot(kind: .hourTens, x: 20, y: 74, images: Array(timeImgs.prefix(3))),
            .slot(kind: .hourOnes, x: 66, y: 74, images: timeImgs),
            .slot(kind: .minuteTens, x: 130, y: 74, images: Array(timeImgs.prefix(6))),
            .slot(kind: .minuteOnes, x: 176, y: 74, images: timeImgs),
            .slot(kind: .weekday, x: 20, y: 24, images: wkImgs),
            .slot(kind: .dayTens, x: 72, y: 24, images: dayImgs),
            .slot(kind: .dayOnes, x: 84, y: 24, images: dayImgs),
            .slot(kind: .batteryIcon, x: 192, y: 28, images: battImgs),
            .slot(kind: .amPm, x: 192, y: 50, images: ampmImgs),
            .counter(kind: .heartRate, x: 24, y: 204, boxW: 46, boxH: 20, digits: 3, align: 1, spacing: 0, images: statImgs),
            .counter(kind: .steps, x: 92, y: 204, boxW: 56, boxH: 20, digits: 5, align: 1, spacing: 0, images: statImgs),
            .counter(kind: .calories, x: 170, y: 204, boxW: 46, boxH: 20, digits: 4, align: 1, spacing: 0, images: statImgs),
        ]

        let bin = DialBinary.build(dialID: "9990002000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "apple_modular", binary: bin, preview: comp)
    }

    // MARK: - 2. Apple Watch Ultra Modular (International Orange + Wayfinder Ticks)

    public static func buildUltra() -> GeneratedDial {
        let w = 240, h = 280
        let ultraOrange = CGColor(red: 1.0, green: 0.35, blue: 0.12, alpha: 1.0)
        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))

        // Ultra bezel ticks along top & bottom edge
        for i in 0..<24 {
            let x = CGFloat(24 + i * 8)
            let isMajor = (i % 4 == 0)
            bg.setFillColor(isMajor ? ultraOrange : CGColor(red: 0.30, green: 0.32, blue: 0.36, alpha: 0.9))
            bg.fill(CGRect(x: x, y: 8, width: 2, height: isMajor ? 7 : 4))
            bg.fill(CGRect(x: x, y: 268 - (isMajor ? 7 : 4), width: 2, height: isMajor ? 7 : 4))
        }

        // Subtle middle telemetry bar
        let bar = CGPath(roundedRect: CGRect(x: 14, y: 186, width: 212, height: 64), cornerWidth: 16, cornerHeight: 16, transform: nil)
        bg.addPath(bar)
        bg.setFillColor(CGColor(red: 0.08, green: 0.09, blue: 0.10, alpha: 1.0))
        bg.fillPath()
        bg.addPath(bar)
        bg.setStrokeColor(CGColor(red: 1.0, green: 0.35, blue: 0.12, alpha: 0.35))
        bg.setLineWidth(1.0)
        bg.strokePath()

        // Vertical separators inside telemetry bar
        bg.setFillColor(CGColor(red: 0.22, green: 0.24, blue: 0.28, alpha: 0.8))
        bg.fill(CGRect(x: 84, y: 198, width: 1, height: 40))
        bg.fill(CGRect(x: 156, y: 198, width: 1, height: 40))

        // Colon dots
        bg.setFillColor(ultraOrange)
        bg.fillEllipse(in: CGRect(x: 116, y: 102, width: 8, height: 8))
        bg.fillEllipse(in: CGRect(x: 116, y: 132, width: 8, height: 8))

        let lblFont = DialGFX.systemFont(size: 10, weight: .bold, design: .monospaced)
        let labels = ["HR", "STEPS", "KCAL"]
        let lx: [CGFloat] = [24, 94, 166]
        for i in 0..<3 {
            let l = DialGFX.renderText(labels[i], width: 52, height: 14, font: lblFont, color: ultraOrange)
            DialGFX.drawSprite(l, into: bg, x: lx[i], y: 194)
        }

        // Giant Ultra Orange digits
        let timeFont = DialGFX.systemFont(size: 68, weight: .heavy, design: .rounded)
        let timeCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 46, height: 74, font: timeFont, color: ultraOrange) }
        let timeImgs = timeCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let topFont = DialGFX.systemFont(size: 15, weight: .bold, design: .monospaced)
        let monCtxs = months.map { DialGFX.renderText($0, width: 38, height: 20, font: topFont, color: CGColor(red: 1, green: 1, blue: 1, alpha: 1)) }
        let monImgs = monCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 38, height: 20, font: topFont, color: ultraOrange) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: topFont, color: CGColor(red: 1, green: 1, blue: 1, alpha: 1)) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let battCtxs = DialGFX.renderBatteryIcons(width: 28, height: 14)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let statFont = DialGFX.systemFont(size: 16, weight: .bold, design: .monospaced)
        let statCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 20, font: statFont, color: CGColor(red: 1, green: 1, blue: 1, alpha: 1)) }
        let statImgs = statCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        DialGFX.drawSprite(wkCtxs[1], into: comp, x: 20, y: 30)
        DialGFX.drawSprite(monCtxs[11], into: comp, x: 64, y: 30)
        DialGFX.drawSprite(dayCtxs[1], into: comp, x: 106, y: 30)
        DialGFX.drawSprite(dayCtxs[4], into: comp, x: 117, y: 30)
        DialGFX.drawSprite(battCtxs[5], into: comp, x: 192, y: 33)

        DialGFX.drawSprite(timeCtxs[1], into: comp, x: 18, y: 84)
        DialGFX.drawSprite(timeCtxs[0], into: comp, x: 66, y: 84)
        DialGFX.drawSprite(timeCtxs[0], into: comp, x: 128, y: 84)
        DialGFX.drawSprite(timeCtxs[9], into: comp, x: 176, y: 84)

        for (i, d) in [6, 8].enumerated() { DialGFX.drawSprite(statCtxs[d], into: comp, x: CGFloat(38 + i * 11), y: 218) }
        for (i, d) in [8, 4, 2, 0].enumerated() { DialGFX.drawSprite(statCtxs[d], into: comp, x: CGFloat(98 + i * 11), y: 218) }
        for (i, d) in [4, 1, 0].enumerated() { DialGFX.drawSprite(statCtxs[d], into: comp, x: CGFloat(176 + i * 11), y: 218) }

        let layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
            .slot(kind: .hourTens, x: 18, y: 84, images: Array(timeImgs.prefix(3))),
            .slot(kind: .hourOnes, x: 66, y: 84, images: timeImgs),
            .slot(kind: .minuteTens, x: 128, y: 84, images: Array(timeImgs.prefix(6))),
            .slot(kind: .minuteOnes, x: 176, y: 84, images: timeImgs),
            .slot(kind: .weekday, x: 20, y: 30, images: wkImgs),
            .slot(kind: .monthName, x: 64, y: 30, images: monImgs),
            .slot(kind: .dayTens, x: 106, y: 30, images: dayImgs),
            .slot(kind: .dayOnes, x: 117, y: 30, images: dayImgs),
            .slot(kind: .batteryIcon, x: 192, y: 33, images: battImgs),
            .counter(kind: .heartRate, x: 26, y: 218, boxW: 46, boxH: 20, digits: 3, align: 1, spacing: 0, images: statImgs),
            .counter(kind: .steps, x: 92, y: 218, boxW: 56, boxH: 20, digits: 5, align: 1, spacing: 0, images: statImgs),
            .counter(kind: .calories, x: 168, y: 218, boxW: 46, boxH: 20, digits: 4, align: 1, spacing: 0, images: statImgs),
        ]

        let bin = DialBinary.build(dialID: "9990003000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "apple_ultra", binary: bin, preview: comp)
    }

    // MARK: - 3. Apple Watch California (Analog Hands + Live Weekday & Date)

    public static func buildCalifornia() -> GeneratedDial {
        let w = 240, h = 280
        let cx: CGFloat = 120, cy: CGFloat = 140
        let bg = DialGFX.makeContext(width: w, height: h)

        // Deep midnight navy radial dial
        let cs = CGColorSpaceCreateDeviceRGB()
        let gradColors = [
            CGColor(red: 0.07, green: 0.13, blue: 0.24, alpha: 1.0),
            CGColor(red: 0.02, green: 0.05, blue: 0.10, alpha: 1.0),
            CGColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 1.0),
        ] as CFArray
        if let grad = CGGradient(colorsSpace: cs, colors: gradColors, locations: [0.0, 0.72, 1.0]) {
            bg.drawRadialGradient(grad, startCenter: CGPoint(x: cx, y: cy), startRadius: 0, endCenter: CGPoint(x: cx, y: cy), endRadius: 150, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }

        // 60-minute railway track ring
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

        // Classic California indices: inverted triangle at 12, Roman X/XI/I/II, bars at 3/9, Arabic 4/5/7/8
        let idxFont = DialGFX.systemFont(size: 20, weight: .semibold, design: .serif)
        let cream = CGColor(red: 0.96, green: 0.94, blue: 0.88, alpha: 1.0)
        let idxRadius: CGFloat = 82

        // Triangle at 12
        bg.beginPath()
        bg.move(to: CGPoint(x: cx - 7, y: cy - idxRadius - 6))
        bg.addLine(to: CGPoint(x: cx + 7, y: cy - idxRadius - 6))
        bg.addLine(to: CGPoint(x: cx, y: cy - idxRadius + 7))
        bg.closePath()
        bg.setFillColor(cream)
        bg.fillPath()

        // Horizontal bars at 3 and 9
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

        // Live Weekday + Day sub-window at 6 o'clock
        let dateFont = DialGFX.systemFont(size: 13, weight: .bold, design: .rounded)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 36, height: 16, font: dateFont, color: CGColor(red: 1.0, green: 0.45, blue: 0.20, alpha: 1.0)) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 10, height: 16, font: dateFont, color: cream) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let battCtxs = DialGFX.renderBatteryIcons(width: 24, height: 12)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        // Analog Hands (upright sprites, centered horizontally, pivoting at (120, 140))
        // Hour hand: 16x76, pivot (8, 66) -> placed at (112, 74)
        let hourCtx = DialGFX.makeContext(width: 16, height: 76)
        hourCtx.clear(CGRect(x: 0, y: 0, width: 16, height: 76))
        hourCtx.addPath(CGPath(roundedRect: CGRect(x: 5, y: 4, width: 6, height: 64), cornerWidth: 3, cornerHeight: 3, transform: nil))
        hourCtx.setFillColor(cream)
        hourCtx.fillPath()
        hourCtx.fillEllipse(in: CGRect(x: 3, y: 61, width: 10, height: 10))

        // Minute hand: 12x104, pivot (6, 94) -> placed at (114, 46)
        let minCtx = DialGFX.makeContext(width: 12, height: 104)
        minCtx.clear(CGRect(x: 0, y: 0, width: 12, height: 104))
        minCtx.addPath(CGPath(roundedRect: CGRect(x: 4, y: 4, width: 4, height: 92), cornerWidth: 2, cornerHeight: 2, transform: nil))
        minCtx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        minCtx.fillPath()
        minCtx.fillEllipse(in: CGRect(x: 2, y: 90, width: 8, height: 8))

        // Second hand: 8x128, pivot (4, 102) -> placed at (116, 38)
        let secCtx = DialGFX.makeContext(width: 8, height: 128)
        secCtx.clear(CGRect(x: 0, y: 0, width: 8, height: 128))
        let secOrange = CGColor(red: 1.0, green: 0.42, blue: 0.12, alpha: 1.0)
        secCtx.setFillColor(secOrange)
        secCtx.fill(CGRect(x: 3, y: 2, width: 2, height: 122))
        secCtx.fillEllipse(in: CGRect(x: 1, y: 99, width: 6, height: 6))

        // Composite preview at 10:09:30 (classic Apple Watch hero pose)
        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        DialGFX.drawSprite(wkCtxs[1], into: comp, x: 92, y: 190)
        DialGFX.drawSprite(dayCtxs[1], into: comp, x: 128, y: 190)
        DialGFX.drawSprite(dayCtxs[4], into: comp, x: 138, y: 190)
        DialGFX.drawSprite(battCtxs[4], into: comp, x: 108, y: 12)
        DialGFX.drawRotatedSprite(hourCtx, into: comp, x: 112, y: 74, pivotX: 8, pivotY: 66, degrees: -55)
        DialGFX.drawRotatedSprite(minCtx, into: comp, x: 114, y: 46, pivotX: 6, pivotY: 94, degrees: 54)
        DialGFX.drawRotatedSprite(secCtx, into: comp, x: 116, y: 38, pivotX: 4, pivotY: 102, degrees: 180)

        let layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
            .slot(kind: .weekday, x: 92, y: 190, images: wkImgs),
            .slot(kind: .dayTens, x: 128, y: 190, images: dayImgs),
            .slot(kind: .dayOnes, x: 138, y: 190, images: dayImgs),
            .slot(kind: .batteryIcon, x: 108, y: 12, images: battImgs),
            .hand(kind: .hour, x: 112, y: 74, pivotX: 8, pivotY: 66, image: LVGLImage.from(context: hourCtx, hasAlpha: true)),
            .hand(kind: .minute, x: 114, y: 46, pivotX: 6, pivotY: 94, image: LVGLImage.from(context: minCtx, hasAlpha: true)),
            .hand(kind: .second, x: 116, y: 38, pivotX: 4, pivotY: 102, image: LVGLImage.from(context: secCtx, hasAlpha: true)),
        ]

        let bin = DialBinary.build(dialID: "9990004000000000001", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "apple_california", binary: bin, preview: comp)
    }

    // MARK: - 4. Apple Watch Meridian (Glacier Blue Pill Ticks + Hollow Hands + 3 Circular Subdials)

    public static func buildMeridian() -> GeneratedDial {
        let w = 240, h = 280
        let cx: CGFloat = 120, cy: CGFloat = 140
        // Slightly cooler ice-blue so RGB565 quantization never shifts warm on the LCD
        let iceBlue = CGColor(red: 0.66, green: 0.84, blue: 1.0, alpha: 1.0)
        let iceDim  = CGColor(red: 0.56, green: 0.72, blue: 0.88, alpha: 0.90)
        let subFill = CGColor(red: 0.075, green: 0.095, blue: 0.125, alpha: 1.0)

        let bg = DialGFX.makeContext(width: w, height: h)
        bg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        bg.fill(CGRect(x: 0, y: 0, width: w, height: h))

        // 12 Meridian pill ticks following the rectangular watch contour
        let tickLen: CGFloat = 20
        let tickW: CGFloat = 3.6
        let rx: CGFloat = 104, ry: CGFloat = 124
        for i in 0..<12 {
            let angle = CGFloat(i) * (.pi / 6.0) - .pi / 2
            let dx = cos(angle), dy = sin(angle)
            // Project ray onto rounded-rect perimeter (superellipse p=4.5)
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

        // 3 Circular Dark Subdials with airy breathing room from the 3/6/9 ticks
        let subR: CGFloat = 27
        let leftCenter   = CGPoint(x: 75, y: 144)
        let rightCenter  = CGPoint(x: 165, y: 144)
        let bottomCenter = CGPoint(x: 120, y: 199)

        for c in [leftCenter, rightCenter, bottomCenter] {
            bg.setFillColor(subFill)
            bg.fillEllipse(in: CGRect(x: c.x - subR, y: c.y - subR, width: subR * 2, height: subR * 2))
        }

        // Left subdial subtle arc gauge accent (matching reference screenshot)
        bg.beginPath()
        bg.addArc(center: leftCenter, radius: subR - 4.5, startAngle: .pi * 0.78, endAngle: .pi * 1.45, clockwise: false)
        bg.setStrokeColor(CGColor(red: 0.35, green: 0.44, blue: 0.54, alpha: 0.45))
        bg.setLineWidth(4.8)
        bg.setLineCap(.round)
        bg.strokePath()
        bg.setFillColor(iceBlue)
        bg.fillEllipse(in: CGRect(x: leftCenter.x - 14, y: leftCenter.y - 21.5, width: 6, height: 6))

        // Labels inside subdials
        let tinyFont = DialGFX.systemFont(size: 9.5, weight: .semibold, design: .rounded)
        let kcalLbl = DialGFX.renderText("KCAL", width: 38, height: 14, font: tinyFont, color: iceDim)
        DialGFX.drawSprite(kcalLbl, into: bg, x: leftCenter.x - 19, y: leftCenter.y + 9)

        let bpmLbl = DialGFX.renderText("BPM", width: 34, height: 14, font: tinyFont, color: iceDim)
        DialGFX.drawSprite(bpmLbl, into: bg, x: rightCenter.x - 17, y: rightCenter.y + 9)

        // Small heart glyph above BPM (right subdial)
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

        // Bottom subdial label
        let stepsLbl = DialGFX.renderText("STEPS", width: 42, height: 14, font: tinyFont, color: iceDim)
        DialGFX.drawSprite(stepsLbl, into: bg, x: bottomCenter.x - 21, y: bottomCenter.y + 8)

        // Minimalist live battery icon tucked under 12 o'clock tick
        let battCtxs = DialGFX.renderBatteryIcons(width: 24, height: 12)
        let battImgs = battCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        // Top Weekday (ice blue) + Day (pure white)
        let topFont = DialGFX.systemFont(size: 18, weight: .semibold, design: .rounded)
        let wkCtxs = weekdays.map { DialGFX.renderText($0, width: 48, height: 22, font: topFont, color: iceBlue) }
        let wkImgs = wkCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let dayCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 22, font: topFont, color: CGColor(red: 1, green: 1, blue: 1, alpha: 1)) }
        let dayImgs = dayCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        // Complication digits (pure crisp white, even 12x18 and 10x16)
        let statFont = DialGFX.systemFont(size: 16, weight: .bold, design: .rounded)
        let statCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 12, height: 18, font: statFont, color: CGColor(red: 1, green: 1, blue: 1, alpha: 1)) }
        let statImgs = statCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        let stepFont = DialGFX.systemFont(size: 13, weight: .bold, design: .rounded)
        let stepCtxs = (0...9).map { DialGFX.renderText("\($0)", width: 10, height: 16, font: stepFont, color: CGColor(red: 1, green: 1, blue: 1, alpha: 1)) }
        let stepImgs = stepCtxs.map { LVGLImage.from(context: $0, hasAlpha: true) }

        // Crisp Meridian Hollow-Outlined Hands + Mechanical Center Pinion
        let white = CGColor(red: 1, green: 1, blue: 1, alpha: 1)
        let black = CGColor(red: 0, green: 0, blue: 0, alpha: 1)

        // Hour hand: 18x78, pivot (9, 68) -> placed at (111, 72)
        let hourCtx = DialGFX.makeContext(width: 18, height: 78)
        hourCtx.clear(CGRect(x: 0, y: 0, width: 18, height: 78))
        hourCtx.setFillColor(white)
        hourCtx.fill(CGRect(x: 8, y: 50, width: 2, height: 18))
        let hBlade = CGPath(roundedRect: CGRect(x: 4.5, y: 4.5, width: 9, height: 47), cornerWidth: 4.5, cornerHeight: 4.5, transform: nil)
        hourCtx.addPath(hBlade)
        hourCtx.setFillColor(black)
        hourCtx.fillPath()
        hourCtx.addPath(hBlade)
        hourCtx.setStrokeColor(white)
        hourCtx.setLineWidth(2.4)
        hourCtx.strokePath()
        // Hollow pinion ring
        hourCtx.setFillColor(black)
        hourCtx.fillEllipse(in: CGRect(x: 5, y: 64, width: 8, height: 8))
        hourCtx.setStrokeColor(white)
        hourCtx.setLineWidth(1.8)
        hourCtx.strokeEllipse(in: CGRect(x: 5, y: 64, width: 8, height: 8))

        // Longer Minute hand: 16x114, pivot (8, 104) -> placed at (112, 36)
        let minCtx = DialGFX.makeContext(width: 16, height: 114)
        minCtx.clear(CGRect(x: 0, y: 0, width: 16, height: 114))
        minCtx.setFillColor(white)
        minCtx.fill(CGRect(x: 7, y: 86, width: 2, height: 18))
        let mBlade = CGPath(roundedRect: CGRect(x: 4, y: 4, width: 8, height: 84), cornerWidth: 4, cornerHeight: 4, transform: nil)
        minCtx.addPath(mBlade)
        minCtx.setFillColor(black)
        minCtx.fillPath()
        minCtx.addPath(mBlade)
        minCtx.setStrokeColor(white)
        minCtx.setLineWidth(2.4)
        minCtx.strokePath()
        // Hollow pinion ring
        minCtx.setFillColor(black)
        minCtx.fillEllipse(in: CGRect(x: 4, y: 100, width: 8, height: 8))
        minCtx.setStrokeColor(white)
        minCtx.setLineWidth(1.8)
        minCtx.strokeEllipse(in: CGRect(x: 4, y: 100, width: 8, height: 8))

        // Second hand: 8x128, pivot (4, 104) -> placed at (116, 36)
        let secCtx = DialGFX.makeContext(width: 8, height: 128)
        secCtx.clear(CGRect(x: 0, y: 0, width: 8, height: 128))
        secCtx.saveGState()
        secCtx.setShouldAntialias(false)
        secCtx.setFillColor(iceBlue)
        secCtx.fill(CGRect(x: 3, y: 4, width: 2, height: 118))
        secCtx.restoreGState()
        secCtx.setFillColor(black)
        secCtx.fillEllipse(in: CGRect(x: 1, y: 101, width: 6, height: 6))
        secCtx.setStrokeColor(white)
        secCtx.setLineWidth(1.4)
        secCtx.strokeEllipse(in: CGRect(x: 1, y: 101, width: 6, height: 6))

        // Composite preview
        let comp = DialGFX.makeContext(width: w, height: h)
        DialGFX.drawSprite(bg, into: comp, x: 0, y: 0)
        DialGFX.drawSprite(battCtxs[4], into: comp, x: 108, y: 48)
        DialGFX.drawSprite(wkCtxs[3], into: comp, x: 84, y: 74)
        DialGFX.drawSprite(dayCtxs[1], into: comp, x: 134, y: 74)
        DialGFX.drawSprite(dayCtxs[4], into: comp, x: 146, y: 74)
        for (i, d) in [3, 8, 0].enumerated() { DialGFX.drawSprite(statCtxs[d], into: comp, x: CGFloat(57 + i * 12), y: 134) }
        for (i, d) in [6, 2].enumerated() { DialGFX.drawSprite(statCtxs[d], into: comp, x: CGFloat(153 + i * 12), y: 134) }
        for (i, d) in [6, 4, 2, 0].enumerated() { DialGFX.drawSprite(stepCtxs[d], into: comp, x: CGFloat(100 + i * 10), y: 189) }
        DialGFX.drawRotatedSprite(hourCtx, into: comp, x: 111, y: 72, pivotX: 9, pivotY: 68, degrees: -55)
        DialGFX.drawRotatedSprite(minCtx, into: comp, x: 112, y: 36, pivotX: 8, pivotY: 104, degrees: 54)
        DialGFX.drawRotatedSprite(secCtx, into: comp, x: 116, y: 36, pivotX: 4, pivotY: 104, degrees: 180)

        let layers: [DialLayer] = [
            .background(LVGLImage.from(context: bg, hasAlpha: false)),
            .slot(kind: .batteryIcon, x: 108, y: 48, images: battImgs),
            .slot(kind: .weekday, x: 84, y: 74, images: wkImgs),
            .slot(kind: .dayTens, x: 134, y: 74, images: dayImgs),
            .slot(kind: .dayOnes, x: 146, y: 74, images: dayImgs),
            .counter(kind: .calories, x: 51, y: 134, boxW: 48, boxH: 18, digits: 4, align: 1, spacing: 0, images: statImgs),
            .counter(kind: .heartRate, x: 147, y: 134, boxW: 36, boxH: 18, digits: 3, align: 1, spacing: 0, images: statImgs),
            .counter(kind: .steps, x: 95, y: 189, boxW: 50, boxH: 16, digits: 5, align: 1, spacing: 0, images: stepImgs),
            .hand(kind: .hour, x: 111, y: 72, pivotX: 9, pivotY: 68, image: LVGLImage.from(context: hourCtx, hasAlpha: true)),
            .hand(kind: .minute, x: 112, y: 36, pivotX: 8, pivotY: 104, image: LVGLImage.from(context: minCtx, hasAlpha: true)),
            .hand(kind: .second, x: 116, y: 36, pivotX: 4, pivotY: 104, image: LVGLImage.from(context: secCtx, hasAlpha: true)),
        ]

        let bin = DialBinary.build(dialID: "9990005000000000003", preview: DialGFX.makePreview160x186(from: comp), layers: layers)
        return GeneratedDial(name: "apple_meridian", binary: bin, preview: comp)
    }
}
