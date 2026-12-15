import AppKit
import CoreGraphics
import Foundation

public struct RGBColor: Codable, Hashable, Sendable {
    public var r: Double
    public var g: Double
    public var b: Double

    public init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    public var cgColor: CGColor {
        CGColor(red: r, green: g, blue: b, alpha: 1.0)
    }

    public static let pureBlack   = RGBColor(r: 0.0, g: 0.0, b: 0.0)
    public static let midnight    = RGBColor(r: 0.05, g: 0.10, b: 0.19)
    public static let pureWhite   = RGBColor(r: 1.0, g: 1.0, b: 1.0)
    public static let iceBlue     = RGBColor(r: 0.66, g: 0.84, b: 1.0)
    public static let ultraOrange = RGBColor(r: 1.0, g: 0.35, b: 0.12)
    public static let mintGreen   = RGBColor(r: 0.20, g: 0.84, b: 0.29)
    public static let coralRed    = RGBColor(r: 1.0, g: 0.25, b: 0.32)
}

public enum DialStyle: String, Codable, CaseIterable, Sendable, Identifiable {
    case meridian
    case ultra
    case modular
    case california
    case numeralsDuo
    case chronograph
    case activityDigital
    case minimalist

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .meridian:        "Meridian"
        case .ultra:           "Ultra"
        case .modular:         "Modular"
        case .california:      "California"
        case .numeralsDuo:     "Numerals Duo"
        case .chronograph:     "Chronograph"
        case .activityDigital: "Activity Digital"
        case .minimalist:      "Minimalist"
        }
    }

    public var isAnalog: Bool {
        switch self {
        case .meridian, .california, .chronograph, .minimalist: return true
        case .ultra, .modular, .numeralsDuo, .activityDigital:  return false
        }
    }
}

public enum HandStyle: String, Codable, CaseIterable, Sendable, Identifiable {
    case hollow
    case solid
    public var id: String { rawValue }
}

public struct DialDocument: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var style: DialStyle
    public var accent: RGBColor
    public var digitColor: RGBColor
    public var backgroundTint: RGBColor
    public var showBattery: Bool
    public var showWeekday: Bool
    public var showDate: Bool
    public var showHeartRate: Bool
    public var showSteps: Bool
    public var showCalories: Bool
    public var handStyle: HandStyle
    public var modified: Date

    public init(
        id: UUID = UUID(),
        name: String,
        style: DialStyle = .meridian,
        accent: RGBColor = .iceBlue,
        digitColor: RGBColor = .pureWhite,
        backgroundTint: RGBColor = .pureBlack,
        showBattery: Bool = true,
        showWeekday: Bool = true,
        showDate: Bool = true,
        showHeartRate: Bool = true,
        showSteps: Bool = true,
        showCalories: Bool = true,
        handStyle: HandStyle = .hollow,
        modified: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.style = style
        self.accent = accent
        self.digitColor = digitColor
        self.backgroundTint = backgroundTint
        self.showBattery = showBattery
        self.showWeekday = showWeekday
        self.showDate = showDate
        self.showHeartRate = showHeartRate
        self.showSteps = showSteps
        self.showCalories = showCalories
        self.handStyle = handStyle
        self.modified = modified
    }

    public static let presets: [DialDocument] = [
        DialDocument(name: "Meridian", style: .meridian, accent: .iceBlue, digitColor: .pureWhite, backgroundTint: .pureBlack, handStyle: .hollow),
        DialDocument(name: "Ultra", style: .ultra, accent: .ultraOrange, digitColor: .pureWhite, backgroundTint: .pureBlack),
        DialDocument(name: "Modular", style: .modular, accent: .coralRed, digitColor: .pureWhite, backgroundTint: .pureBlack),
        DialDocument(name: "California", style: .california, accent: .ultraOrange, digitColor: .pureWhite, backgroundTint: .midnight, showHeartRate: false, showSteps: false, showCalories: false, handStyle: .solid),
        DialDocument(name: "Numerals Duo", style: .numeralsDuo, accent: .ultraOrange, digitColor: .pureWhite, backgroundTint: .pureBlack, showHeartRate: false, showSteps: false, showCalories: false),
        DialDocument(name: "Chronograph", style: .chronograph, accent: .ultraOrange, digitColor: .pureWhite, backgroundTint: .pureBlack, handStyle: .solid),
        DialDocument(name: "Activity Digital", style: .activityDigital, accent: .mintGreen, digitColor: .pureWhite, backgroundTint: .pureBlack),
        DialDocument(name: "Minimalist", style: .minimalist, accent: .iceBlue, digitColor: .pureWhite, backgroundTint: .pureBlack, showHeartRate: false, showSteps: false, showCalories: false, handStyle: .hollow),
    ]

    public func compile() -> GeneratedDial {
        AppleDials.build(from: self)
    }
}
