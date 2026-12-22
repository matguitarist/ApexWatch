import AppKit
import CoreGraphics
import CoreText

/// The second dozen of built-in faces, drawn with `DialCanvas`.
enum MoreDials {
    private static let center = DialCanvas.center

    private static func grey(_ white: CGFloat, _ alpha: CGFloat = 1) -> CGColor { CGColor(red: white, green: white, blue: white, alpha: alpha) }

    // MARK: Analog

    /// A military field watch: 12 and 24 hours.
    static func field(_ doc: DialDocument, _ state: DialPreviewState) -> GeneratedDial {
        let ink = doc.digitColor.cgColor, accent = doc.accent.cgColor
        let c = DialCanvas(doc, state, decor: { g in
            g.ticks(every: 1, skipping: 5, from: 108, to: 114, width: 1.5, color: grey(0.7))
            g.ticks(every: 5, from: 102, to: 114, width: 4, color: accent)
            let big = DialGFX.systemFont(size: 24, weight: .bold, design: .rounded), small = DialGFX.systemFont(size: 11, weight: .semibold, design: .rounded)
            for hour in 1...12 {
                g.text("\(hour)", at: CGContext.onDial(Double(hour * 5), 85), font: big, color: ink)
                g.text("\(hour + 12)", at: CGContext.onDial(Double(hour * 5), 62), font: small, color: accent)
            }
        })
        c.battery(x: 106, y: 100)
        c.date(x: 120, y: 164, size: 15)
        c.hand(.hour, length: 58, width: 10, blade: .sword, color: ink, lume: accent)
        c.hand(.minute, length: 92, width: 8, blade: .sword, color: ink, lume: accent)
        c.hand(.second, length: 100, width: 2, tail: 22, blade: .needle, color: accent, hub: 4)
        return c.finish(name: "field", number: 14)
    }

    /// A dive watch: a colored bezel and large round markers.
    static func diver(_ doc: DialDocument, _ state: DialPreviewState) -> GeneratedDial {
        let ink = doc.digitColor.cgColor, accent = doc.accent.cgColor
        let c = DialCanvas(doc, state, decor: { g in
            g.setStrokeColor(accent)
            g.setLineWidth(24)
            g.strokeEllipse(in: CGRect(x: center.x - 105, y: center.y - 105, width: 210, height: 210))
            g.setStrokeColor(grey(0.8))
            g.setLineWidth(1.5)
            for radius in [CGFloat(93), 117] { g.strokeEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)) }
            let font = DialGFX.systemFont(size: 15, weight: .heavy, design: .rounded)
            for minute in stride(from: 5, to: 60, by: 5) {
                if minute % 10 == 0 { g.text("\(minute)", at: CGContext.onDial(Double(minute), 105), font: font, color: grey(1), turned: CGFloat(minute) * 6 + (20...40 ~= minute ? 180 : 0)) }
                else {
                    g.move(to: CGContext.onDial(Double(minute), 99))
                    g.addLine(to: CGContext.onDial(Double(minute), 111))
                    g.setStrokeColor(grey(1)); g.setLineWidth(3); g.strokePath()
                }
            }
            g.fillPolygon([CGPoint(x: 111, y: 28), CGPoint(x: 129, y: 28), CGPoint(x: 120, y: 44)], grey(1))
            for hour in 1...11 {
                let p = CGContext.onDial(Double(hour * 5), 76)
                g.setFillColor(ink)
                if hour % 3 == 0 {
                    g.saveGState()
                    g.translateBy(x: p.x, y: p.y)
                    g.rotate(by: CGFloat(hour) * .pi / 6)
                    g.fill(CGRect(x: -5, y: -12, width: 10, height: 24))
                    g.restoreGState()
                } else { g.fillEllipse(in: CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)) }
            }
            g.fillPolygon([CGPoint(x: 107, y: 54), CGPoint(x: 133, y: 54), CGPoint(x: 120, y: 78)], ink)
        })
        c.battery(x: 106, y: 94, color: ink)
        c.date(x: 120, y: 166, size: 14, color: ink)
        c.hand(.hour, length: 52, width: 14, blade: .sword, color: ink, lume: accent, hub: 7)
        c.hand(.minute, length: 84, width: 10, blade: .sword, color: ink, lume: accent, hub: 7)
        c.hand(.second, length: 88, width: 2, tail: 20, blade: .needle, color: accent, hub: 5)
        return c.finish(name: "diver", number: 15)
    }

    /// A dress watch with Roman numerals.
    static func roman(_ doc: DialDocument, _ state: DialPreviewState) -> GeneratedDial {
        let ink = doc.digitColor.cgColor, accent = doc.accent.cgColor
        let c = DialCanvas(doc, state, decor: { g in
            g.setStrokeColor(ink)
            g.setLineWidth(1)
            for radius in [CGFloat(114), 108, 70] { g.strokeEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)) }
            g.ticks(every: 1, from: 108, to: 114, width: 1, color: ink)
            g.ticks(every: 5, from: 106, to: 114, width: 3, color: ink)
            let font = CTFontCreateWithName("Didot-Bold" as CFString, 25, nil)
            for (i, numeral) in ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"].enumerated() {
                g.text(numeral, at: CGContext.onDial(Double(i * 5), 89), font: font, color: ink, turned: CGFloat(i) * 30 + (4...8 ~= i ? 180 : 0))
            }
        })
        c.battery(x: 106, y: 96, color: ink)
        c.date(x: 120, y: 168, size: 14, weight: .medium, design: .serif, color: ink, dayColor: accent)
        c.hand(.hour, length: 60, width: 10, tail: 12, blade: .leaf, color: ink)
        c.hand(.minute, length: 98, width: 8, tail: 12, blade: .leaf, color: ink)
        c.hand(.second, length: 100, width: 2, tail: 20, blade: .needle, color: accent, hub: 3)
        return c.finish(name: "roman", number: 16)
    }

    /// A pilot's watch: minutes outside, hours inside.
    static func pilot(_ doc: DialDocument, _ state: DialPreviewState) -> GeneratedDial {
        let ink = doc.digitColor.cgColor, accent = doc.accent.cgColor
        let c = DialCanvas(doc, state, decor: { g in
            g.ticks(every: 1, skipping: 5, from: 109, to: 115, width: 1.5, color: ink)
            g.ticks(every: 5, from: 104, to: 115, width: 3.5, color: ink)
            let big = DialGFX.systemFont(size: 23, weight: .semibold, design: .default), small = DialGFX.systemFont(size: 13, weight: .semibold, design: .default)
            for i in 1...11 { g.text("\(i * 5)", at: CGContext.onDial(Double(i * 5), 87), font: big, color: ink) }
            g.setStrokeColor(grey(0.6)); g.setLineWidth(1.2)
            g.strokeEllipse(in: CGRect(x: center.x - 44, y: center.y - 44, width: 88, height: 88))
            for hour in 1...12 { g.text("\(hour)", at: CGContext.onDial(Double(hour * 5), 56), font: small, color: ink) }
            g.fillPolygon([CGPoint(x: 120, y: 41), CGPoint(x: 131, y: 60), CGPoint(x: 109, y: 60)], ink)
            g.setFillColor(ink)
            g.fillEllipse(in: CGRect(x: 97, y: 43, width: 6, height: 6)); g.fillEllipse(in: CGRect(x: 137, y: 43, width: 6, height: 6))
        })
        c.battery(x: 106, y: 106, color: grey(0.8))
        c.date(x: 120, y: 157, size: 12)
        c.hand(.hour, length: 48, width: 14, tail: 10, blade: .sword, color: ink, hub: 6)
        c.hand(.minute, length: 92, width: 10, tail: 12, blade: .sword, color: ink, hub: 6)
        c.hand(.second, length: 102, width: 2, tail: 26, blade: .needle, color: accent, hub: 4)
        return c.finish(name: "pilot", number: 17)
    }

    /// A light, almost empty dial.
    static func bauhaus(_ doc: DialDocument, _ state: DialPreviewState) -> GeneratedDial {
        let ink = doc.digitColor.cgColor, accent = doc.accent.cgColor
        let c = DialCanvas(doc, state, decor: { g in
            g.ticks(every: 1, skipping: 5, from: 104, to: 112, width: 1, color: ink)
            g.ticks(every: 5, from: 94, to: 112, width: 2, color: ink)
            let font = CTFontCreateWithName("Futura-Medium" as CFString, 20, nil)
            for hour in [12, 2, 4, 8, 10] { g.text("\(hour)", at: CGContext.onDial(Double(hour * 5), 78), font: font, color: ink) }
            g.setFillColor(accent)
            g.fillEllipse(in: CGRect(x: 108, y: 206, width: 24, height: 24))
        })
        c.battery(x: 106, y: 92, color: ink)
        c.date(x: 120, y: 172, size: 13, weight: .medium, design: .default, color: ink, dayColor: ink)
        c.hand(.hour, length: 60, width: 5, tail: 0, blade: .baton, color: ink, hub: 6)
        c.hand(.minute, length: 96, width: 4, tail: 0, blade: .baton, color: ink, hub: 6)
        c.hand(.second, length: 100, width: 2, tail: 24, blade: .needle, color: accent, hub: 4)
        return c.finish(name: "bauhaus", number: 18)
    }

    // MARK: Digital

    /// Heart rate, steps and energy in a row, each under its symbol.
    private static let stats: [(CounterKind, String)] = [(.heartRate, "heart.fill"), (.steps, "figure.walk"), (.calories, "flame.fill")]

    /// Thin digits over northern lights.
    static func aurora(_ doc: DialDocument, _ state: DialPreviewState) -> GeneratedDial {
        let c = DialCanvas(doc, state, base: { g in
            g.gradient([(0, RGBColor(r: 0.02, g: 0.03, b: 0.12)), (1, RGBColor(r: 0.03, g: 0.10, b: 0.16))], from: .zero, to: CGPoint(x: 0, y: 280))
            g.glow(doc.accent, at: CGPoint(x: 50, y: 70), radius: 150, strength: 0.6)
            g.glow(RGBColor(r: 0.45, g: 0.30, b: 0.95), at: CGPoint(x: 210, y: 40), radius: 150, strength: 0.55)
            g.glow(RGBColor(r: 0.10, g: 0.70, b: 0.90), at: CGPoint(x: 150, y: 190), radius: 130, strength: 0.35)
        }, decor: { g in
            for (i, stat) in stats.enumerated() where [doc.showHeartRate, doc.showSteps, doc.showCalories][i] {
                g.symbol(stat.1, at: CGPoint(x: 52 + CGFloat(i) * 68, y: 212), size: 18, color: doc.accent.cgColor)
            }
            g.setFillColor(doc.digitColor.cgColor)
            for y in [CGFloat(122), 146] { g.fillEllipse(in: CGRect(x: 117, y: y, width: 6, height: 6)) }
        })
        c.battery(x: 106, y: 20, color: c.ink)
        c.date(x: 120, y: 58, size: 18, weight: .medium, color: c.ink)
        let time = DialCanvas.digits(DialGFX.systemFont(size: 80, weight: .thin, design: .default), c.ink, width: 48, height: 72)
        c.hours(time, x: (14, 62), y: 100)
        c.minutes(time, x: (130, 178), y: 100)
        for (i, stat) in stats.enumerated() { c.counter(stat.0, x: 52 + i * 68, y: 226, size: 16, weight: .medium) }
        return c.finish(name: "aurora", number: 19)
    }

    /// Everything at once, in tiles.
    static func dashboard(_ doc: DialDocument, _ state: DialPreviewState) -> GeneratedDial {
        let colors = [RGBColor(r: 1, g: 0.30, b: 0.40), doc.accent, RGBColor(r: 1, g: 0.62, b: 0.20)].map(\.cgColor)
        let tiles = [CGRect(x: 10, y: 128, width: 106, height: 64), CGRect(x: 124, y: 128, width: 106, height: 64), CGRect(x: 10, y: 200, width: 106, height: 64)]
        let c = DialCanvas(doc, state, decor: { g in
            for rect in tiles + [CGRect(x: 124, y: 200, width: 106, height: 64)] {
                g.addPath(CGPath(roundedRect: rect, cornerWidth: 16, cornerHeight: 16, transform: nil))
                g.setFillColor(CGColor(red: 0.13, green: 0.14, blue: 0.17, alpha: 0.92))
                g.fillPath()
            }
            for (i, stat) in stats.enumerated() where [doc.showHeartRate, doc.showSteps, doc.showCalories][i] {
                g.symbol(stat.1, at: CGPoint(x: tiles[i].midX, y: tiles[i].minY + 18), size: 18, color: colors[i])
            }
            g.setFillColor(doc.digitColor.cgColor)
            for y in [CGFloat(56), 80] { g.fillEllipse(in: CGRect(x: 116, y: y, width: 8, height: 8)) }
        })
        let time = DialCanvas.digits(DialGFX.systemFont(size: 76, weight: .bold), c.ink, width: 46, height: 72)
        c.hours(time, x: (18, 64), y: 36)
        c.minutes(time, x: (130, 176), y: 36)
        for (i, stat) in stats.enumerated() { c.counter(stat.0, x: Int(tiles[i].midX), y: Int(tiles[i].minY) + 32, size: 21) }
        c.battery(x: 163, y: 212)
        c.date(x: 177, y: 234, size: 17)
        return c.finish(name: "dashboard", number: 20)
    }

    /// Green text on black, like an old computer.
    static func terminal(_ doc: DialDocument, _ state: DialPreviewState) -> GeneratedDial {
        let accent = doc.accent.cgColor, dim = accent.copy(alpha: 0.55)!
        let rows: [(CounterKind, String)] = [(.heartRate, AppleDials.label("BPM")), (.steps, AppleDials.label("STEPS")), (.calories, "KCAL")]
        let c = DialCanvas(doc, state, decor: { g in
            let font = DialGFX.systemFont(size: 17, weight: .medium, design: .monospaced)
            g.text("~ $", at: CGPoint(x: 38, y: 40), font: font, color: dim)
            for (i, row) in rows.enumerated() where [doc.showHeartRate, doc.showSteps, doc.showCalories][i] {
                let sprite = DialGFX.renderText(row.1, width: 70, height: 24, font: font, color: dim)
                DialGFX.drawSprite(sprite, into: g, x: 28 - CGFloat(5 - row.1.count) * 5.25, y: 158 + CGFloat(i) * 28)
                g.setStrokeColor(dim); g.setLineWidth(1); g.setLineDash(phase: 0, lengths: [2, 4])
                g.move(to: CGPoint(x: 104, y: 171 + CGFloat(i) * 28)); g.addLine(to: CGPoint(x: 140, y: 171 + CGFloat(i) * 28)); g.strokePath()
            }
            g.setLineDash(phase: 0, lengths: [])
            g.setFillColor(accent)
            for y in [CGFloat(90), 112] { g.fill(CGRect(x: 116, y: y, width: 8, height: 8)) }
            g.fill(CGRect(x: 28, y: 246, width: 12, height: 18))
            g.setFillColor(grey(0, 0.28))
            for y in stride(from: CGFloat(0), to: 280, by: 4) { g.fill(CGRect(x: 0, y: y, width: 240, height: 1)) }
        })
        c.date(x: 124, y: 30, size: 17, weight: .medium, design: .monospaced, color: accent, dayColor: accent)
        c.battery(x: 186, y: 34)
        let time = DialCanvas.digits(DialGFX.systemFont(size: 70, weight: .semibold, design: .monospaced), accent, width: 46, height: 64)
        c.hours(time, x: (22, 68), y: 74)
        c.minutes(time, x: (126, 172), y: 74)
        for (i, row) in rows.enumerated() { c.counter(row.0, x: 180, y: 158 + i * 28, size: 18, weight: .semibold, design: .monospaced, color: accent) }
        return c.finish(name: "terminal", number: 21)
    }

    /// Hills in front of a low sun.
    static func horizon(_ doc: DialDocument, _ state: DialPreviewState) -> GeneratedDial {
        let c = DialCanvas(doc, state, base: { g in
            g.gradient([(0, RGBColor(r: 0.13, g: 0.10, b: 0.33)), (0.5, RGBColor(r: 0.72, g: 0.28, b: 0.45)), (0.75, doc.accent)], from: .zero, to: CGPoint(x: 0, y: 280))
            g.setFillColor(CGColor(red: 1, green: 0.90, blue: 0.68, alpha: 1))
            g.fillEllipse(in: CGRect(x: 136, y: 150, width: 56, height: 56))
            let hills: [(CGFloat, CGFloat, CGFloat, RGBColor)] = [(196, 12, 0.021, RGBColor(r: 0.42, g: 0.17, b: 0.38)), (216, 10, 0.030, RGBColor(r: 0.24, g: 0.10, b: 0.28)), (238, 7, 0.024, RGBColor(r: 0.09, g: 0.05, b: 0.15))]
            for (i, hill) in hills.enumerated() {
                let line = stride(from: CGFloat(0), through: 240, by: 4).map { x in
                    CGPoint(x: x, y: hill.0 + sin(x * hill.2 + CGFloat(i) * 1.9) * hill.1 + sin(x * hill.2 * 2.7 + CGFloat(i)) * hill.1 * 0.4)
                }
                g.fillPolygon(line + [CGPoint(x: 240, y: 280), CGPoint(x: 0, y: 280)], hill.3.cgColor)
            }
        }, decor: { g in
            if doc.showSteps { g.symbol("figure.walk", at: CGPoint(x: 78, y: 256), size: 16, color: doc.digitColor.cgColor) }
        })
        c.date(x: 120, y: 26, size: 17, color: c.ink)
        let hour = DialCanvas.digits(DialGFX.systemFont(size: 78, weight: .bold), c.ink, width: 48, height: 72)
        c.hours(hour, x: (18, 66), y: 58)
        let minute = DialCanvas.digits(DialGFX.systemFont(size: 78, weight: .light), c.ink, width: 48, height: 72)
        c.minutes(minute, x: (124, 172), y: 58)
        c.counter(.steps, x: 124, y: 244, size: 18)
        return c.finish(name: "horizon", number: 22)
    }

    /// Two glowing lines of digits.
    static func neon(_ doc: DialDocument, _ state: DialPreviewState) -> GeneratedDial {
        func tubes(_ color: RGBColor) -> [CGContext] {
            let font = DialGFX.systemFont(size: 84, weight: .medium)
            return (0...9).map { digit in
                let context = DialGFX.makeContext(width: 54, height: 80)
                let core = DialGFX.renderText("\(digit)", width: 54, height: 80, font: font, color: color.cgColor)
                context.setShadow(offset: .zero, blur: 6, color: color.cgColor)
                DialGFX.drawSprite(core, into: context, x: 0, y: 0)
                context.setShadow(offset: .zero, blur: 0, color: nil)
                DialGFX.drawSprite(DialGFX.renderText("\(digit)", width: 54, height: 80, font: DialGFX.systemFont(size: 84, weight: .ultraLight), color: grey(1, 0.85)), into: context, x: 0, y: 0)
                return context
            }
        }
        let c = DialCanvas(doc, state, base: { g in
            g.glow(doc.accent, at: CGPoint(x: 120, y: 88), radius: 130, strength: 0.22)
            g.glow(doc.digitColor, at: CGPoint(x: 120, y: 190), radius: 130, strength: 0.22)
        })
        c.hours(tubes(doc.accent), x: (62, 124), y: 48)
        c.minutes(tubes(doc.digitColor), x: (62, 124), y: 146)
        c.battery(x: 106, y: 16)
        c.date(x: 120, y: 242, size: 17, color: c.accent, dayColor: c.ink)
        return c.finish(name: "neon", number: 23)
    }

    /// Blocky digits and a coin, like an old video game.
    static func arcade(_ doc: DialDocument, _ state: DialPreviewState) -> GeneratedDial {
        let glyphs = ["01110100011001110101110011000101110", "00100011000010000100001000010001110", "01110100010000100010001000100011111", "11111000100010000010000011000101110",
                      "00010001100101010010111110001000010", "11111100001111000001000011000101110", "00110010001000011110100011000101110", "11111000010001000100010000100001000",
                      "01110100011000101110100011000101110", "01110100011000101111000010001001100"]
        func blocks(_ pixel: Int, _ color: CGColor) -> [CGContext] {
            glyphs.map { glyph in
                let context = DialGFX.makeContext(width: pixel * 6, height: pixel * 8)
                context.setShouldAntialias(false)
                for (i, bit) in glyph.enumerated() where bit == "1" {
                    let rect = CGRect(x: (i % 5) * pixel, y: (i / 5) * pixel, width: pixel, height: pixel)
                    if pixel > 4 { context.setFillColor(grey(0.35)); context.fill(rect.offsetBy(dx: 2, dy: 3)) }
                    context.setFillColor(color)
                    context.fill(rect)
                }
                return context
            }
        }
        func sprite(_ g: CGContext, _ rows: [String], x: Int, y: Int, pixel: Int, _ color: CGColor) {
            g.setFillColor(color)
            for (r, row) in rows.enumerated() { for (i, bit) in row.enumerated() where bit == "#" { g.fill(CGRect(x: x + i * pixel, y: y + r * pixel, width: pixel, height: pixel)) } }
        }
        let accent = doc.accent.cgColor
        let c = DialCanvas(doc, state, decor: { g in
            g.setShouldAntialias(false)
            for (i, star) in [(30, 70), (92, 62), (204, 74), (60, 176), (150, 60), (214, 168), (120, 182)].enumerated() {
                g.setFillColor(grey(i % 2 == 0 ? 0.6 : 0.35)); g.fill(CGRect(x: star.0, y: star.1, width: 3, height: 3))
            }
            for column in 0..<15 { for row in 0..<2 {
                g.setFillColor(row == 0 ? CGColor(red: 0.30, green: 0.75, blue: 0.30, alpha: 1) : CGColor(red: 0.55, green: 0.32, blue: 0.16, alpha: 1))
                g.fill(CGRect(x: column * 16, y: 248 + row * 16, width: 15, height: 15))
            } }
            g.setFillColor(doc.digitColor.cgColor)
            for y in [104, 126] { g.fill(CGRect(x: 116, y: y, width: 8, height: 8)) }
            if doc.showHeartRate { sprite(g, [".#.#.", "#####", "#####", ".###.", "..#.."], x: 26, y: 208, pixel: 4, CGColor(red: 1, green: 0.25, blue: 0.32, alpha: 1)) }
            if doc.showSteps { sprite(g, [".###.", "##.##", "#.#.#", "##.##", ".###."], x: 116, y: 208, pixel: 4, accent) }
            g.setShouldAntialias(true)
        })
        c.date(x: 90, y: 30, size: 17, weight: .heavy, design: .monospaced)
        c.battery(x: 180, y: 34)
        let time = blocks(8, c.ink)
        c.hours(time, x: (16, 64), y: 92)
        c.minutes(time, x: (134, 182), y: 92)
        c.counter(.heartRate, x: 76, y: 210, sprites: blocks(2, c.ink))
        c.counter(.steps, x: 176, y: 210, sprites: blocks(2, c.ink))
        return c.finish(name: "arcade", number: 24)
    }

    /// Dim red digits that spare your eyes in the dark.
    static func night(_ doc: DialDocument, _ state: DialPreviewState) -> GeneratedDial {
        let c = DialCanvas(doc, state, decor: { g in
            g.setFillColor(doc.digitColor.cgColor)
            for y in [CGFloat(122), 150] { g.fillEllipse(in: CGRect(x: 117, y: y, width: 6, height: 6)) }
        })
        let time = DialCanvas.digits(DialGFX.systemFont(size: 88, weight: .light), c.ink, width: 50, height: 76)
        c.hours(time, x: (12, 62), y: 100)
        c.minutes(time, x: (128, 178), y: 100)
        c.date(x: 120, y: 194, size: 17, weight: .regular)
        c.battery(x: 106, y: 66)
        return c.finish(name: "night", number: 25)
    }
}
