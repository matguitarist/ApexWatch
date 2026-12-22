import AppKit
import CoreGraphics
import CoreText

/// Lays out a watchface once: everything placed goes into both the preview and the watch's layers.
final class DialCanvas {
    static let width = 240, height = 280
    static let center = CGPoint(x: 120, y: 140)

    let doc: DialDocument
    let state: DialPreviewState
    var accent: CGColor { doc.accent.cgColor }
    var ink: CGColor { doc.digitColor.cgColor }
    private let preview: CGContext
    private var layers: [DialLayer]

    /// `base` paints under the person's photo, `decor` over it.
    init(_ doc: DialDocument, _ state: DialPreviewState, base: (CGContext) -> Void = { _ in }, decor: (CGContext) -> Void = { _ in }) {
        self.doc = doc
        self.state = state
        let background = DialGFX.makeContext(width: Self.width, height: Self.height)
        background.setFillColor(doc.backgroundTint.cgColor)
        background.fill(CGRect(x: 0, y: 0, width: Self.width, height: Self.height))
        base(background)
        AppleDials.drawPhotoBackground(into: background, doc: doc, width: Self.width, height: Self.height)
        decor(background)
        preview = DialGFX.makeContext(width: Self.width, height: Self.height)
        DialGFX.drawSprite(background, into: preview, x: 0, y: 0)
        layers = [.background(LVGLImage.from(context: background, hasAlpha: false))]
    }

    func finish(name: String, number: Int) -> GeneratedDial {
        let id = String(format: "9990%03d000000000001", number)
        return GeneratedDial(name: name, binary: DialBinary.build(dialID: id, preview: DialGFX.makePreview160x186(from: preview), layers: layers), preview: preview)
    }

    // MARK: Sprites

    static func digits(_ font: CTFont, _ color: CGColor, width: Int, height: Int) -> [CGContext] {
        (0...9).map { DialGFX.renderText("\($0)", width: width, height: height, font: font, color: color) }
    }

    private func slot(_ kind: SlotKind, _ sprites: [CGContext], shown: Int, x: Int, y: Int) {
        DialGFX.drawSprite(sprites[shown], into: preview, x: CGFloat(x), y: CGFloat(y))
        layers.append(.slot(kind: kind, x: x, y: y, images: sprites.map { LVGLImage.from(context: $0, hasAlpha: true) }))
    }

    // MARK: Time and date

    func hours(_ sprites: [CGContext], x: (Int, Int), y: Int) {
        slot(.hourTens, Array(sprites.prefix(3)), shown: state.hourDigits[0], x: x.0, y: y)
        slot(.hourOnes, sprites, shown: state.hourDigits[1], x: x.1, y: y)
    }

    func minutes(_ sprites: [CGContext], x: (Int, Int), y: Int) {
        slot(.minuteTens, Array(sprites.prefix(6)), shown: state.minuteDigits[0], x: x.0, y: y)
        slot(.minuteOnes, sprites, shown: state.minuteDigits[1], x: x.1, y: y)
    }

    /// Weekday and day number side by side, centered on `x`.
    func date(x: Int, y: Int, size: CGFloat = 16, weight: NSFont.Weight = .semibold, design: NSFontDescriptor.SystemDesign = .rounded, color: CGColor? = nil, dayColor: CGColor? = nil) {
        let font = DialGFX.systemFont(size: size, weight: weight, design: design)
        let nameWidth = Int(size * 1.4) * 2, digitWidth = Int(size * 0.375) * 2, height = Int(size * 0.65) * 2
        let gap = doc.showWeekday && doc.showDate ? 4 : 0
        var left = x - ((doc.showWeekday ? nameWidth : 0) + gap + (doc.showDate ? 2 * digitWidth : 0)) / 2
        if doc.showWeekday {
            let names = AppleDials.weekdays.map { DialGFX.renderText($0, width: nameWidth, height: height, font: font, color: color ?? accent) }
            slot(.weekday, names, shown: state.weekday % 7, x: left, y: y)
            left += nameWidth + gap
        }
        if doc.showDate {
            let digits = Self.digits(font, dayColor ?? ink, width: digitWidth, height: height)
            slot(.dayTens, digits, shown: state.dayDigits[0], x: left, y: y)
            slot(.dayOnes, digits, shown: state.dayDigits[1], x: left + digitWidth, y: y)
        }
    }

    func battery(x: Int, y: Int, color: CGColor? = nil) {
        guard doc.showBattery else { return }
        slot(.batteryIcon, DialGFX.renderBatteryIcons(width: 28, height: 14, accent: color ?? accent), shown: state.batteryIndex, x: x, y: y)
    }

    // MARK: Numbers

    func shows(_ kind: CounterKind) -> Bool {
        switch kind {
        case .heartRate: doc.showHeartRate
        case .steps: doc.showSteps
        case .calories: doc.showCalories
        }
    }

    /// A live number centered on `x`.
    func counter(_ kind: CounterKind, x: Int, y: Int, size: CGFloat = 18, weight: NSFont.Weight = .bold, design: NSFontDescriptor.SystemDesign = .rounded, color: CGColor? = nil) {
        let font = DialGFX.systemFont(size: size, weight: weight, design: design)
        counter(kind, x: x, y: y, sprites: Self.digits(font, color ?? ink, width: Int(size * 0.34) * 2, height: Int(size * 0.62) * 2))
    }

    func counter(_ kind: CounterKind, x: Int, y: Int, sprites: [CGContext]) {
        guard shows(kind) else { return }
        let (value, count) = switch kind {
        case .heartRate: (state.heartRate, 3)
        case .steps: (state.steps, 5)
        case .calories: (state.calories, 4)
        }
        let w = sprites[0].width, h = sprites[0].height
        let shown = state.digits(of: value)
        for (i, digit) in shown.enumerated() {
            DialGFX.drawSprite(sprites[digit], into: preview, x: CGFloat(x) - CGFloat(shown.count * w) / 2 + CGFloat(i * w), y: CGFloat(y))
        }
        layers.append(.counter(kind: kind, x: x - count * w / 2, y: y, boxW: count * w, boxH: h, digits: count, align: 1, spacing: 0,
                               images: sprites.map { LVGLImage.from(context: $0, hasAlpha: true) }))
    }

    // MARK: Hands

    enum Blade { case baton, sword, leaf, needle }

    /// A hand from the center of the dial. `doc.handStyle` picks outline or solid for all but needles.
    func hand(_ kind: HandKind, length: Int, width: Int, tail: Int = 14, blade: Blade, color: CGColor, lume: CGColor? = nil, hub: CGFloat = 5) {
        let w = (max(width, Int(hub * 2)) + 5) / 2 * 2, h = (length + tail + 5) / 2 * 2, pivot = length + 2
        let context = DialGFX.makeContext(width: w, height: h)
        let mid = CGFloat(w) / 2, half = CGFloat(width) / 2, top: CGFloat = 2, base = CGFloat(pivot), end = CGFloat(pivot + tail)
        let shape = CGMutablePath()
        switch blade {
        case .baton:
            shape.addRoundedRect(in: CGRect(x: mid - half, y: top, width: CGFloat(width), height: end - top), cornerWidth: half, cornerHeight: half)
        case .sword:
            shape.addLines(between: [CGPoint(x: mid, y: top), CGPoint(x: mid + half, y: top + CGFloat(length) * 0.22), CGPoint(x: mid + half * 0.55, y: end),
                                     CGPoint(x: mid - half * 0.55, y: end), CGPoint(x: mid - half, y: top + CGFloat(length) * 0.22)])
            shape.closeSubpath()
        case .leaf:
            shape.move(to: CGPoint(x: mid, y: top))
            shape.addQuadCurve(to: CGPoint(x: mid, y: base), control: CGPoint(x: mid + half * 2, y: base * 0.6))
            shape.addQuadCurve(to: CGPoint(x: mid, y: top), control: CGPoint(x: mid - half * 2, y: base * 0.6))
        case .needle:
            shape.addRect(CGRect(x: mid - half, y: top, width: CGFloat(width), height: end - top))
        }
        let hollow = doc.handStyle == .hollow && blade != .needle
        if hollow {
            context.addPath(shape)
            context.setStrokeColor(color)
            context.setLineWidth(2)
            context.setLineJoin(.round)
            context.strokePath()
        } else {
            context.addPath(shape)
            context.setFillColor(color)
            context.fillPath()
        }
        if let lume, width >= 6, !hollow {
            let inset = CGRect(x: mid - half + 2, y: top + CGFloat(length) * 0.24, width: CGFloat(width) - 4, height: CGFloat(length) * 0.42)
            context.addPath(CGPath(roundedRect: inset, cornerWidth: 1, cornerHeight: 1, transform: nil))
            context.setFillColor(lume)
            context.fillPath()
        }
        context.setFillColor(color)
        context.fillEllipse(in: CGRect(x: mid - hub, y: base - hub, width: hub * 2, height: hub * 2))
        let angle: CGFloat = switch kind {
        case .hour: state.hourAngleDeg
        case .minute: state.minuteAngleDeg
        case .second: 210
        }
        let x = Int(Self.center.x) - w / 2, y = Int(Self.center.y) - pivot
        DialGFX.drawRotatedSprite(context, into: preview, x: CGFloat(x), y: CGFloat(y), pivotX: mid, pivotY: base, degrees: angle)
        layers.append(.hand(kind: kind, x: x, y: y, pivotX: w / 2, pivotY: pivot, image: LVGLImage.from(context: context, hasAlpha: true)))
    }
}

/// Drawing shared by the backgrounds.
extension CGContext {
    /// The point at `radius` from the dial's center; 0 is noon, 60 a full turn.
    static func onDial(_ minute: Double, _ radius: CGFloat) -> CGPoint {
        let angle = minute / 60 * 2 * .pi - .pi / 2
        return CGPoint(x: DialCanvas.center.x + cos(angle) * radius, y: DialCanvas.center.y + sin(angle) * radius)
    }

    func ticks(every step: Int, skipping skip: Int = 0, from inner: CGFloat, to outer: CGFloat, width: CGFloat, color: CGColor, cap: CGLineCap = .butt) {
        for minute in stride(from: 0, to: 60, by: step) where skip == 0 || minute % skip != 0 {
            move(to: Self.onDial(Double(minute), inner))
            addLine(to: Self.onDial(Double(minute), outer))
        }
        setStrokeColor(color)
        setLineWidth(width)
        setLineCap(cap)
        strokePath()
    }

    func text(_ text: String, at point: CGPoint, font: CTFont, color: CGColor, turned degrees: CGFloat = 0) {
        let sprite = DialGFX.renderText(text, width: 80, height: 44, font: font, color: color)
        DialGFX.drawRotatedSprite(sprite, into: self, x: point.x - 40, y: point.y - 22, pivotX: 40, pivotY: 22, degrees: degrees)
    }

    func symbol(_ name: String, at point: CGPoint, size: CGFloat, color: CGColor) {
        let look = NSImage.SymbolConfiguration(pointSize: size * 4, weight: .semibold).applying(.init(paletteColors: [NSColor(cgColor: color) ?? .white]))
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(look),
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        let scale = size / CGFloat(max(cg.width, cg.height)), w = CGFloat(cg.width) * scale, h = CGFloat(cg.height) * scale
        saveGState()
        interpolationQuality = .high
        translateBy(x: point.x - w / 2, y: point.y + h / 2)
        scaleBy(x: 1, y: -1)
        draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        restoreGState()
    }

    func gradient(_ stops: [(CGFloat, RGBColor)], from start: CGPoint, to end: CGPoint) {
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: stops.map(\.1.cgColor) as CFArray, locations: stops.map(\.0)) else { return }
        drawLinearGradient(gradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    func glow(_ color: RGBColor, at point: CGPoint, radius: CGFloat, strength: CGFloat) {
        let colors = [color.cgColor.copy(alpha: strength)!, color.cgColor.copy(alpha: 0)!]
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1]) else { return }
        drawRadialGradient(gradient, startCenter: point, startRadius: 0, endCenter: point, endRadius: radius, options: [])
    }

    func fillPolygon(_ points: [CGPoint], _ color: CGColor) {
        addLines(between: points)
        closePath()
        setFillColor(color)
        fillPath()
    }
}
