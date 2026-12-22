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
    case galaxyUltra
    case pixelConcentric
    case garminSport
    case retroDigital
    case field
    case diver
    case roman
    case pilot
    case bauhaus
    case aurora
    case dashboard
    case terminal
    case horizon
    case neon
    case arcade
    case night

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
        case .galaxyUltra:     "Galaxy Info"
        case .pixelConcentric: "Pixel Concentric"
        case .garminSport:     "Garmin Sport"
        case .retroDigital:    "Retro Digital"
        case .field:           "Field"
        case .diver:           "Diver"
        case .roman:           "Roman"
        case .pilot:           "Pilot"
        case .bauhaus:         "Bauhaus"
        case .aurora:          "Aurora"
        case .dashboard:       "Dashboard"
        case .terminal:        "Terminal"
        case .horizon:         "Horizon"
        case .neon:            "Neon"
        case .arcade:          "Arcade"
        case .night:           "Night Red"
        }
    }

    public var isAnalog: Bool {
        switch self {
        case .meridian, .california, .chronograph, .minimalist, .field, .diver, .roman, .pilot, .bauhaus:
            return true
        case .ultra, .modular, .numeralsDuo, .activityDigital, .galaxyUltra, .pixelConcentric, .garminSport, .retroDigital,
             .aurora, .dashboard, .terminal, .horizon, .neon, .arcade, .night:
            return false
        }
    }

    /// Which live numbers the face has room for.
    public var numbers: Set<CounterKind> {
        switch self {
        case .california, .numeralsDuo, .minimalist, .field, .diver, .roman, .pilot, .bauhaus, .neon, .night: []
        case .horizon: [.steps]
        case .arcade: [.heartRate, .steps]
        default: [.heartRate, .steps, .calories]
        }
    }
}

public enum HandStyle: String, Codable, CaseIterable, Sendable, Identifiable {
    case hollow
    case solid
    public var id: String { rawValue }
}

public struct DialPreviewState: Equatable, Sendable {
    public var hour: Int
    public var minute: Int
    public var weekday: Int
    public var day: Int
    public var battery: Int
    public var heartRate: Int
    public var steps: Int
    public var calories: Int

    public init(
        hour: Int = 10,
        minute: Int = 9,
        weekday: Int = 1,
        day: Int = 14,
        battery: Int = 82,
        heartRate: Int = 72,
        steps: Int = 8420,
        calories: Int = 340
    ) {
        self.hour = hour
        self.minute = minute
        self.weekday = weekday
        self.day = day
        self.battery = battery
        self.heartRate = heartRate
        self.steps = steps
        self.calories = calories
    }

    public static let `default` = DialPreviewState()

    public var totalMinutes: Int {
        get { hour * 60 + minute }
        set {
            let clamped = max(0, min(1439, newValue))
            hour = clamped / 60
            minute = clamped % 60
        }
    }

    public var formattedTime: String {
        String(format: "%02d:%02d", hour, minute)
    }

    public var hourDigits: [Int] {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return [h12 / 10, h12 % 10]
    }

    public var minuteDigits: [Int] {
        [minute / 10, minute % 10]
    }

    public var dayDigits: [Int] {
        [day / 10, day % 10]
    }

    public var batteryIndex: Int {
        max(0, min(5, Int((Double(battery) / 100.0 * 5.0).rounded())))
    }

    public var hourAngleDeg: CGFloat {
        let h = Double(hour % 12) + Double(minute) / 60.0
        return CGFloat(h * 30.0)
    }

    public var minuteAngleDeg: CGFloat {
        CGFloat(Double(minute) * 6.0)
    }

    public var isPM: Bool { hour >= 12 }

    public func digits(of value: Int) -> [Int] {
        let s = String(max(0, value))
        return s.compactMap { $0.wholeNumberValue }
    }
}

public struct DialDocument: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var style: DialStyle
    public var accent: RGBColor
    public var digitColor: RGBColor
    public var backgroundTint: RGBColor
    public var backgroundImageData: Data?
    public var backgroundDim: Double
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
        backgroundImageData: Data? = nil,
        backgroundDim: Double = 0.45,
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
        self.backgroundImageData = backgroundImageData
        self.backgroundDim = backgroundDim
        self.showBattery = showBattery
        self.showWeekday = showWeekday
        self.showDate = showDate
        self.showHeartRate = showHeartRate
        self.showSteps = showSteps
        self.showCalories = showCalories
        self.handStyle = handStyle
        self.modified = modified
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, style, accent, digitColor, backgroundTint
        case backgroundImageData, backgroundDim
        case showBattery, showWeekday, showDate, showHeartRate, showSteps, showCalories
        case handStyle, modified
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        style = try c.decode(DialStyle.self, forKey: .style)
        accent = try c.decode(RGBColor.self, forKey: .accent)
        digitColor = try c.decode(RGBColor.self, forKey: .digitColor)
        backgroundTint = try c.decode(RGBColor.self, forKey: .backgroundTint)
        backgroundImageData = try c.decodeIfPresent(Data.self, forKey: .backgroundImageData)
        backgroundDim = try c.decodeIfPresent(Double.self, forKey: .backgroundDim) ?? 0.45
        showBattery = try c.decode(Bool.self, forKey: .showBattery)
        showWeekday = try c.decode(Bool.self, forKey: .showWeekday)
        showDate = try c.decode(Bool.self, forKey: .showDate)
        showHeartRate = try c.decode(Bool.self, forKey: .showHeartRate)
        showSteps = try c.decode(Bool.self, forKey: .showSteps)
        showCalories = try c.decode(Bool.self, forKey: .showCalories)
        handStyle = try c.decode(HandStyle.self, forKey: .handStyle)
        modified = try c.decode(Date.self, forKey: .modified)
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
        DialDocument(name: "Galaxy Info", style: .galaxyUltra, accent: RGBColor(r: 0.22, g: 0.62, b: 1.0), digitColor: .pureWhite, backgroundTint: .pureBlack),
        DialDocument(name: "Pixel Concentric", style: .pixelConcentric, accent: RGBColor(r: 0.56, g: 0.85, b: 0.62), digitColor: .pureWhite, backgroundTint: .pureBlack),
        DialDocument(name: "Garmin Sport", style: .garminSport, accent: RGBColor(r: 0.98, g: 0.78, b: 0.14), digitColor: .pureWhite, backgroundTint: .pureBlack),
        DialDocument(name: "Retro Digital", style: .retroDigital, accent: RGBColor(r: 0.30, g: 0.92, b: 0.68), digitColor: .pureWhite, backgroundTint: .pureBlack),
        DialDocument(name: "Field", style: .field, accent: RGBColor(r: 0.80, g: 0.74, b: 0.52), backgroundTint: RGBColor(r: 0.10, g: 0.12, b: 0.09), handStyle: .solid),
        DialDocument(name: "Diver", style: .diver, accent: RGBColor(r: 0.06, g: 0.32, b: 0.66), backgroundTint: RGBColor(r: 0.02, g: 0.05, b: 0.10), handStyle: .solid),
        DialDocument(name: "Roman", style: .roman, accent: RGBColor(r: 0.62, g: 0.12, b: 0.16), digitColor: RGBColor(r: 0.10, g: 0.13, b: 0.24), backgroundTint: RGBColor(r: 0.96, g: 0.94, b: 0.88), handStyle: .solid),
        DialDocument(name: "Pilot", style: .pilot, accent: .ultraOrange, handStyle: .solid),
        DialDocument(name: "Bauhaus", style: .bauhaus, accent: RGBColor(r: 0.90, g: 0.20, b: 0.14), digitColor: RGBColor(r: 0.12, g: 0.12, b: 0.13), backgroundTint: RGBColor(r: 0.95, g: 0.95, b: 0.93), handStyle: .solid),
        DialDocument(name: "Aurora", style: .aurora, accent: RGBColor(r: 0.25, g: 0.92, b: 0.62)),
        DialDocument(name: "Dashboard", style: .dashboard, accent: RGBColor(r: 0.30, g: 0.72, b: 1.0)),
        DialDocument(name: "Terminal", style: .terminal, accent: RGBColor(r: 0.32, g: 0.95, b: 0.45)),
        DialDocument(name: "Horizon", style: .horizon, accent: RGBColor(r: 0.99, g: 0.62, b: 0.36)),
        DialDocument(name: "Neon", style: .neon, accent: RGBColor(r: 1.0, g: 0.22, b: 0.62), digitColor: RGBColor(r: 0.20, g: 0.88, b: 1.0)),
        DialDocument(name: "Arcade", style: .arcade, accent: RGBColor(r: 1.0, g: 0.80, b: 0.20), backgroundTint: RGBColor(r: 0.06, g: 0.06, b: 0.20)),
        DialDocument(name: "Night Red", style: .night, accent: RGBColor(r: 0.55, g: 0.08, b: 0.05), digitColor: RGBColor(r: 0.86, g: 0.14, b: 0.09)),
    ]

    public func compile(preview: DialPreviewState = .default) -> GeneratedDial {
        AppleDials.build(from: self, preview: preview)
    }
}
