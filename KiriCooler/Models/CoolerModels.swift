import SwiftUI
import UIKit

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Theo thiết bị"
        case .light: return "Sáng"
        case .dark: return "Tối"
        }
    }

    var iconName: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum CoolingMode: UInt8, CaseIterable, Identifiable, Equatable {
    case low = 0x11
    case medium = 0x12
    case high = 0x13
    case aiSmart = 0x14
    case manual = 0x15

    var id: UInt8 { rawValue }

    var shortCode: String {
        switch self {
        case .low: return "L1"
        case .medium: return "L2"
        case .high: return "L3"
        case .aiSmart: return "AI"
        case .manual: return "MAX"
        }
    }

    var title: String {
        switch self {
        case .low: return "Thấp"
        case .medium: return "Trung bình"
        case .high: return "Cao"
        case .aiSmart: return "AI Thông minh"
        case .manual: return "Tùy chỉnh"
        }
    }

    var iconName: String {
        switch self {
        case .low: return "wind"
        case .medium: return "fanblades"
        case .high: return "fanblades.fill"
        case .aiSmart: return "cpu"
        case .manual: return "bolt.fill"
        }
    }

    static var presetModes: [CoolingMode] {
        [.low, .medium, .high, .aiSmart]
    }
}

enum RGBMode: UInt8, CaseIterable, Identifiable, Equatable {
    case normalRainbow = 0x01
    case fortune = 0x02
    case victory = 0x03
    case rollercoaster = 0x04
    case breathing = 0x05
    case singleColor = 0x06

    var id: UInt8 { rawValue }

    var title: String {
        switch self {
        case .normalRainbow: return "Cầu vồng"
        case .fortune: return "Tài lộc"
        case .victory: return "Chiến thắng"
        case .rollercoaster: return "Tàu lượn"
        case .breathing: return "Nhịp thở"
        case .singleColor: return "Đơn sắc"
        }
    }

    var iconName: String {
        switch self {
        case .normalRainbow: return "paintpalette.fill"
        case .fortune: return "sparkles"
        case .victory: return "trophy.fill"
        case .rollercoaster: return "waveform.path"
        case .breathing: return "aqi.medium"
        case .singleColor: return "circle.lefthalf.filled"
        }
    }

    /// Modes 0x03, 0x05, and 0x06 include 3 RGB bytes in 0xB7 packets.
    var usesCustomColor: Bool {
        switch self {
        case .victory, .breathing, .singleColor:
            return true
        case .normalRainbow, .fortune, .rollercoaster:
            return false
        }
    }

    /// Modes 0x02..0x05 expose an LED animation speed slider (1..100).
    var supportsSpeed: Bool {
        switch self {
        case .fortune, .victory, .rollercoaster, .breathing:
            return true
        case .normalRainbow, .singleColor:
            return false
        }
    }

    /// Only Single Color (0x06) exposes an LED brightness slider (1..100).
    var supportsBrightness: Bool {
        self == .singleColor
    }
}

struct RGBColor: Equatable {
    var r: UInt8
    var g: UInt8
    var b: UInt8

    static let defaultRed = RGBColor(r: 0x5C, g: 0x00, b: 0x00)
    static let cyan = RGBColor(r: 0x00, g: 0xE5, b: 0xFF)

    var swiftUIColor: Color {
        Color(
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0
        )
    }

    var hexString: String {
        String(format: "#%02X%02X%02X", r, g, b)
    }

    static func fromSwiftUIColor(_ color: Color) -> RGBColor {
        let uiColor = UIColor(color)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let clamp: (CGFloat) -> UInt8 = { val in
            UInt8(max(0, min(255, Int((val * 255.0).rounded()))))
        }
        return RGBColor(r: clamp(red), g: clamp(green), b: clamp(blue))
    }

    static let presets: [(name: String, color: RGBColor)] = [
        ("Đỏ", RGBColor(r: 255, g: 30, b: 30)),
        ("Cam", RGBColor(r: 255, g: 120, b: 0)),
        ("Vàng", RGBColor(r: 255, g: 245, b: 0)),
        ("Lục", RGBColor(r: 31, g: 255, b: 21)),
        ("Ngọc", RGBColor(r: 110, g: 251, b: 255)),
        ("Dương", RGBColor(r: 35, g: 125, b: 255)),
        ("Tím", RGBColor(r: 169, g: 96, b: 255)),
        ("Trắng", RGBColor(r: 255, g: 255, b: 255))
    ]
}

struct CoolerStatus: Equatable {
    var isPoweredOn: Bool = false
    var mode: CoolingMode = .aiSmart
    var tempRaw: UInt8 = 66
    var fanSpeed: Int = 0
    var voltageRaw: UInt8 = 0
    var powerWatts: Int = 0
    var hasReceivedTelemetry: Bool = false

    func temperatureCelsius(offset: Int) -> Int {
        Int(tempRaw) - offset
    }

    var inputVoltage: Double {
        Double(voltageRaw) / 10.0
    }

    var isOverclockActive: Bool {
        mode == .manual && fanSpeed >= 100
    }
}

struct RGBStatus: Equatable {
    var brightness: Int = 100
    var mode: RGBMode = .normalRainbow
    var speed: Int = 50
    var color: RGBColor = .cyan
    var hasReceivedState: Bool = false

    var isLightsOff: Bool {
        brightness == 0
    }
}

struct BLEPacketLog: Identifiable {
    let id = UUID()
    let timestamp: Date
    let direction: String
    let command: String
    let hex: String
}

struct DiscoveredCooler: Identifiable, Equatable {
    let id: UUID
    let name: String
    let rssi: Int
    let isKiriDevice: Bool
}
