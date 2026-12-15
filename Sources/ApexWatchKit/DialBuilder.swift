import AppKit
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - LVGL Image Asset (Big-Endian RGB565 / RGB565A8)

public struct LVGLImage: Hashable, Sendable {
    public let width: Int
    public let height: Int
    public let hasAlpha: Bool
    public let pixels: Data

    public init(width: Int, height: Int, hasAlpha: Bool, pixels: Data) {
        self.width = width
        self.height = height
        self.hasAlpha = hasAlpha
        self.pixels = pixels
    }

    public var cf: UInt32 { hasAlpha ? 5 : 4 }

    public func encoded() -> Data {
        let hdr: UInt32 = (cf & 0x1F) | ((UInt32(width) & 0x7FF) << 10) | ((UInt32(height) & 0x7FF) << 21)
        var out = Data(capacity: 4 + pixels.count)
        out.append(UInt8(hdr & 0xFF))
        out.append(UInt8((hdr >> 8) & 0xFF))
        out.append(UInt8((hdr >> 16) & 0xFF))
        out.append(UInt8((hdr >> 24) & 0xFF))
        out.append(pixels)
        return out
    }

    public static func from(context ctx: CGContext, hasAlpha: Bool) -> LVGLImage {
        let w = ctx.width
        let h = ctx.height
        let ptr = ctx.data!.assumingMemoryBound(to: UInt8.self)
        if !hasAlpha {
            var out = Data(count: w * h * 2)
            out.withUnsafeMutableBytes { raw in
                let dst = raw.bindMemory(to: UInt8.self)
                for i in 0..<(w * h) {
                    let r = UInt16(ptr[i * 4])
                    let g = UInt16(ptr[i * 4 + 1])
                    let b = UInt16(ptr[i * 4 + 2])
                    let rgb565: UInt16 = ((r & 0xF8) << 8) | ((g & 0xFC) << 3) | (b >> 3)
                    dst[i * 2]     = UInt8((rgb565 >> 8) & 0xFF)
                    dst[i * 2 + 1] = UInt8(rgb565 & 0xFF)
                }
            }
            return LVGLImage(width: w, height: h, hasAlpha: false, pixels: out)
        } else {
            var out = Data(count: w * h * 3)
            out.withUnsafeMutableBytes { raw in
                let dst = raw.bindMemory(to: UInt8.self)
                for i in 0..<(w * h) {
                    let a = ptr[i * 4 + 3]
                    var r = UInt16(ptr[i * 4])
                    var g = UInt16(ptr[i * 4 + 1])
                    var b = UInt16(ptr[i * 4 + 2])
                    if a > 0 && a < 255 {
                        let af = Double(a) / 255.0
                        r = UInt16(min(255.0, Double(r) / af))
                        g = UInt16(min(255.0, Double(g) / af))
                        b = UInt16(min(255.0, Double(b) / af))
                    }
                    let rgb565: UInt16 = ((r & 0xF8) << 8) | ((g & 0xFC) << 3) | (b >> 3)
                    dst[i * 3]     = UInt8((rgb565 >> 8) & 0xFF)
                    dst[i * 3 + 1] = UInt8(rgb565 & 0xFF)
                    dst[i * 3 + 2] = a
                }
            }
            return LVGLImage(width: w, height: h, hasAlpha: true, pixels: out)
        }
    }
}

// MARK: - Watchface Layer Definitions

public enum HandKind: UInt8, Sendable {
    case hour = 1
    case minute = 2
    case second = 3
}

public enum SlotKind: UInt8, Sendable {
    case hourTens = 1
    case hourOnes = 2
    case minuteTens = 3
    case minuteOnes = 4
    case monthName = 7
    case monthTens = 8
    case monthOnes = 9
    case dayTens = 10
    case dayOnes = 11
    case batteryIcon = 23
    case amPm = 24
    case weekday = 31
}

public enum CounterKind: UInt8, Sendable {
    case heartRate = 3
    case steps = 4
    case calories = 5
}

public enum DialLayer: Sendable {
    case background(LVGLImage)
    case hand(kind: HandKind, x: Int, y: Int, pivotX: Int, pivotY: Int, image: LVGLImage)
    case slot(kind: SlotKind, x: Int, y: Int, images: [LVGLImage])
    case counter(kind: CounterKind, x: Int, y: Int, boxW: Int, boxH: Int, digits: Int, align: UInt8, spacing: Int, images: [LVGLImage])

    public var typeCode: UInt8 {
        switch self {
        case .background: return 1
        case .hand:       return 2
        case .slot:       return 6
        case .counter:    return 11
        }
    }
}

// MARK: - Binary Serializer (0x20B8 Header + Deduplicated LVGL Asset Pool)

public enum DialBinary {
    public static let headerSize = 0x20B8
    public static let flashAddr: UInt32 = 0x06A00000
    public static let maxFlashBytes = 512 * 1024

    public static func build(dialID: String, preview: LVGLImage, layers: [DialLayer]) -> Data {
        var header = Data(count: headerSize)
        var assetPool = Data()
        var offsetCache: [LVGLImage: UInt32] = [:]

        func appendU16(_ buf: inout Data, at pos: Int, _ val: UInt16) {
            buf[pos]     = UInt8(val & 0xFF)
            buf[pos + 1] = UInt8((val >> 8) & 0xFF)
        }

        func appendU32(_ buf: inout Data, at pos: Int, _ val: UInt32) {
            buf[pos]     = UInt8(val & 0xFF)
            buf[pos + 1] = UInt8((val >> 8) & 0xFF)
            buf[pos + 2] = UInt8((val >> 16) & 0xFF)
            buf[pos + 3] = UInt8((val >> 24) & 0xFF)
        }

        func addAsset(_ img: LVGLImage) -> UInt32 {
            if let existing = offsetCache[img] { return existing }
            let rel = UInt32(assetPool.count)
            assetPool.append(img.encoded())
            offsetCache[img] = rel
            return rel
        }

        // Preview MUST live at relative offset 0
        _ = addAsset(preview)

        // Header prefix: flash address, version "00100", dial ID
        appendU32(&header, at: 0x0000, flashAddr)
        let ver = Array("00100".utf8)
        header.replaceSubrange(0x000C..<(0x000C + ver.count), with: ver)
        let idBytes = Array(dialID.prefix(32).utf8)
        header.replaceSubrange(0x006C..<(0x006C + idBytes.count), with: idBytes)

        // Ordered layer type table at 0x0090
        for (i, layer) in layers.enumerated() where i < 40 {
            header[0x0090 + i] = layer.typeCode
        }

        // Packed layer descriptors starting at 0x00B8
        var pos = 0x00B8
        for layer in layers {
            switch layer {
            case .background(let img):
                let off = addAsset(img)
                header[pos] = 1
                header[pos + 1] = 0
                appendU16(&header, at: pos + 2, 0)
                appendU16(&header, at: pos + 4, 0)
                appendU16(&header, at: pos + 6, 0)
                appendU32(&header, at: pos + 8, off)
                pos += 12

            case .hand(let kind, let x, let y, let px, let py, let img):
                let off = addAsset(img)
                header[pos] = 2
                header[pos + 1] = kind.rawValue
                appendU16(&header, at: pos + 2, UInt16(x))
                appendU16(&header, at: pos + 4, UInt16(y))
                appendU16(&header, at: pos + 6, 0)
                appendU32(&header, at: pos + 8, off)
                appendU16(&header, at: pos + 12, UInt16(img.height))
                appendU16(&header, at: pos + 14, UInt16(img.width))
                appendU16(&header, at: pos + 16, 0)
                appendU16(&header, at: pos + 18, 360)
                appendU16(&header, at: pos + 20, UInt16(px))
                appendU16(&header, at: pos + 22, UInt16(py))
                pos += 24

            case .slot(let kind, let x, let y, let imgs):
                header[pos] = 6
                header[pos + 1] = kind.rawValue
                appendU16(&header, at: pos + 2, UInt16(x))
                appendU16(&header, at: pos + 4, UInt16(y))
                appendU16(&header, at: pos + 6, 0)
                for (i, img) in imgs.prefix(31).enumerated() {
                    appendU32(&header, at: pos + 8 + i * 4, addAsset(img))
                }
                pos += 132

            case .counter(let kind, let x, let y, let bw, let bh, let digits, let align, let spacing, let imgs):
                header[pos] = 11
                header[pos + 1] = kind.rawValue
                appendU16(&header, at: pos + 2, UInt16(bw))
                appendU16(&header, at: pos + 4, UInt16(bh))
                appendU16(&header, at: pos + 6, UInt16(x))
                appendU16(&header, at: pos + 8, UInt16(y))
                header[pos + 10] = UInt8(digits)
                header[pos + 11] = align
                appendU16(&header, at: pos + 12, UInt16(spacing))
                appendU16(&header, at: pos + 14, 0)
                for (i, img) in imgs.prefix(30).enumerated() {
                    appendU32(&header, at: pos + 16 + i * 4, addAsset(img))
                }
                pos += 136
            }
        }

        var result = header
        result.append(assetPool)
        return result
    }

    public struct InspectedDial: @unchecked Sendable {
        public let dialID: String
        public let totalBytes: Int
        public let layerTypes: [UInt8]
        public let previewWidth: Int
        public let previewHeight: Int
        public let previewImage: CGImage?
        public let rawData: Data
    }

    public enum InspectError: Error, LocalizedError {
        case tooSmall
        case tooLarge(Int)
        case invalidHeader

        public var errorDescription: String? {
            switch self {
            case .tooSmall: return "File is too small to be a valid watchface binary."
            case .tooLarge(let bytes): return "Watchface is \(bytes / 1024) KB, exceeding the 512 KB flash limit."
            case .invalidHeader: return "Unrecognized watchface header or preview bitmap."
            }
        }
    }

    public static func inspect(_ data: Data) throws -> InspectedDial {
        guard data.count >= headerSize + 4 else { throw InspectError.tooSmall }
        guard data.count <= maxFlashBytes else { throw InspectError.tooLarge(data.count) }

        let bytes = [UInt8](data)
        let addr = UInt32(bytes[0]) | (UInt32(bytes[1]) << 8) | (UInt32(bytes[2]) << 16) | (UInt32(bytes[3]) << 24)
        // Official dials use 0x06A00000 or similar 0x06xxxxxx flash base
        guard (addr & 0xFF000000) == 0x06000000 || addr == 0 else {
            throw InspectError.invalidHeader
        }

        let idSlice = bytes[0x006C..<0x008C].prefix { $0 != 0 }
        let dialID = String(bytes: idSlice, encoding: .utf8) ?? ""
        let layerTypes = Array(bytes[0x0090..<0x00B8].prefix { $0 != 0 })

        let p = headerSize
        let hdr = UInt32(bytes[p]) | (UInt32(bytes[p + 1]) << 8) | (UInt32(bytes[p + 2]) << 16) | (UInt32(bytes[p + 3]) << 24)
        let cf = hdr & 0x1F
        let pw = Int((hdr >> 10) & 0x7FF)
        let ph = Int((hdr >> 21) & 0x7FF)
        guard pw > 0, ph > 0, pw <= 400, ph <= 400, (cf == 4 || cf == 5) else {
            throw InspectError.invalidHeader
        }

        let bpp = (cf == 5) ? 3 : 2
        let pixStart = p + 4
        guard pixStart + pw * ph * bpp <= bytes.count else {
            throw InspectError.invalidHeader
        }

        var rgba = [UInt8](repeating: 0, count: pw * ph * 4)
        for i in 0..<(pw * ph) {
            let src = pixStart + i * bpp
            let hi = UInt16(bytes[src])
            let lo = UInt16(bytes[src + 1])
            let rgb565 = (hi << 8) | lo
            let r = Int(((rgb565 >> 11) & 0x1F) * 255 / 31)
            let g = Int(((rgb565 >> 5) & 0x3F) * 255 / 63)
            let b = Int((rgb565 & 0x1F) * 255 / 31)
            let a = (cf == 5) ? Int(bytes[src + 2]) : 255
            rgba[i * 4]     = UInt8((r * a) / 255)
            rgba[i * 4 + 1] = UInt8((g * a) / 255)
            rgba[i * 4 + 2] = UInt8((b * a) / 255)
            rgba[i * 4 + 3] = UInt8(a)
        }

        let cs = CGColorSpaceCreateDeviceRGB()
        var cgImg: CGImage?
        rgba.withUnsafeMutableBytes { raw in
            if let ctx = CGContext(
                data: raw.baseAddress,
                width: pw,
                height: ph,
                bitsPerComponent: 8,
                bytesPerRow: pw * 4,
                space: cs,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) {
                cgImg = ctx.makeImage()
            }
        }

        return InspectedDial(
            dialID: dialID,
            totalBytes: data.count,
            layerTypes: layerTypes,
            previewWidth: pw,
            previewHeight: ph,
            previewImage: cgImg,
            rawData: data
        )
    }
}

// MARK: - CoreGraphics Drawing Helpers

public enum DialGFX {
    public static func makeContext(width: Int, height: Int) -> CGContext {
        let cs = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
        return ctx
    }

    public static func systemFont(size: CGFloat, weight: NSFont.Weight, design: NSFontDescriptor.SystemDesign = .rounded) -> CTFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight).fontDescriptor
        let desc = base.withDesign(design) ?? base
        return (NSFont(descriptor: desc, size: size) ?? NSFont.systemFont(ofSize: size, weight: weight)) as CTFont
    }

    public static func renderText(
        _ text: String,
        width: Int,
        height: Int,
        font: CTFont,
        color: CGColor,
        background: CGColor? = nil
    ) -> CGContext {
        let ctx = makeContext(width: width, height: height)
        if let bg = background {
            ctx.setFillColor(bg)
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        } else {
            ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
        }
        let attrs: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: color,
        ]
        let attrStr = CFAttributedStringCreate(nil, text as CFString, attrs as CFDictionary)!
        let line = CTLineCreateWithAttributedString(attrStr)
        let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)

        ctx.saveGState()
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
        let x = (CGFloat(width) - bounds.width) / 2.0 - bounds.origin.x
        let y = (CGFloat(height) - bounds.height) / 2.0 - bounds.origin.y
        ctx.textPosition = CGPoint(x: x, y: y)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
        return ctx
    }

    public static func drawSprite(_ src: CGContext, into dst: CGContext, x: CGFloat, y: CGFloat) {
        guard let img = src.makeImage() else { return }
        dst.saveGState()
        dst.translateBy(x: x, y: y + CGFloat(src.height))
        dst.scaleBy(x: 1, y: -1)
        dst.draw(img, in: CGRect(x: 0, y: 0, width: src.width, height: src.height))
        dst.restoreGState()
    }

    public static func drawRotatedSprite(_ src: CGContext, into dst: CGContext, x: CGFloat, y: CGFloat, pivotX: CGFloat, pivotY: CGFloat, degrees: CGFloat) {
        guard let img = src.makeImage() else { return }
        dst.saveGState()
        dst.translateBy(x: x + pivotX, y: y + pivotY)
        dst.rotate(by: degrees * .pi / 180.0)
        dst.translateBy(x: -pivotX, y: CGFloat(src.height) - pivotY)
        dst.scaleBy(x: 1, y: -1)
        dst.draw(img, in: CGRect(x: 0, y: 0, width: src.width, height: src.height))
        dst.restoreGState()
    }

    public static func makePreview160x186(from composite240x280: CGContext) -> LVGLImage {
        let prev = makeContext(width: 160, height: 186)
        if let img = composite240x280.makeImage() {
            prev.saveGState()
            prev.translateBy(x: 0, y: 186)
            prev.scaleBy(x: 1, y: -1)
            prev.interpolationQuality = .high
            prev.draw(img, in: CGRect(x: 0, y: 0, width: 160, height: 186))
            prev.restoreGState()
        }
        return LVGLImage.from(context: prev, hasAlpha: false)
    }

    public static func savePNG(_ ctx: CGContext, to url: URL) throws {
        guard let img = ctx.makeImage(),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            return
        }
        CGImageDestinationAddImage(dest, img, nil)
        CGImageDestinationFinalize(dest)
    }

    public static func renderBatteryIcons(width: Int = 28, height: Int = 14, accent: CGColor? = nil) -> [CGContext] {
        // 6 levels: 0 (critical red), 1 (low amber), 2..5 (accent or green)
        let fills: [CGFloat] = [0.08, 0.25, 0.45, 0.65, 0.85, 1.0]
        let outlineColor = accent?.copy(alpha: 0.85) ?? CGColor(red: 0.72, green: 0.75, blue: 0.80, alpha: 0.9)
        let normalFill = accent ?? CGColor(red: 0.20, green: 0.84, blue: 0.29, alpha: 1.0)
        return fills.enumerated().map { idx, frac in
            let ctx = makeContext(width: width, height: height)
            ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
            let bodyW = CGFloat(width - 4)
            let bodyRect = CGRect(x: 1, y: 1, width: bodyW - 1, height: CGFloat(height - 2))
            let bodyPath = CGPath(roundedRect: bodyRect, cornerWidth: 3, cornerHeight: 3, transform: nil)
            ctx.addPath(bodyPath)
            ctx.setStrokeColor(outlineColor)
            ctx.setLineWidth(1.4)
            ctx.strokePath()
            // Cap
            ctx.setFillColor(outlineColor)
            ctx.fill(CGRect(x: bodyW + 1, y: CGFloat(height) / 2 - 2.5, width: 2.2, height: 5))
            // Inner fill
            let fillColor: CGColor
            if idx == 0 {
                fillColor = CGColor(red: 1.0, green: 0.23, blue: 0.19, alpha: 1.0)
            } else if idx == 1 {
                fillColor = CGColor(red: 1.0, green: 0.62, blue: 0.04, alpha: 1.0)
            } else {
                fillColor = normalFill
            }
            let innerMax = bodyW - 5
            let innerW = max(2, innerMax * frac)
            let inner = CGPath(roundedRect: CGRect(x: 3, y: 3, width: innerW, height: CGFloat(height - 6)), cornerWidth: 1.5, cornerHeight: 1.5, transform: nil)
            ctx.addPath(inner)
            ctx.setFillColor(fillColor)
            ctx.fillPath()
            return ctx
        }
    }
}
