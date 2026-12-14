import SwiftUI

struct ThemePalette {
    let colorScheme: ColorScheme

    let housingTop: Color
    let housingBottom: Color
    let housingBorder: Color

    let wellBackground: Color
    let wellBorder: Color

    let surfaceElevated: Color
    let surfaceBorder: Color

    let buttonTop: Color
    let buttonBottom: Color
    let buttonBorder: Color
    let buttonHighlight: Color

    let pillTrack: Color
    let pillThumbTop: Color
    let pillThumbBottom: Color

    let textPrimary: Color
    let textSecondary: Color
    let textTertiary: Color

    let amber: Color
    let stopRed: Color
    let stopSurface: Color

    let dialStops: [Gradient.Stop]
    let dialTickMajor: Color
    let dialTickMedium: Color
    let dialTickMinor: Color
    let dialLabel: Color
    let dialDeadZone: Color

    let heatmapEmpty: Color
    let heatmapLevels: [Color]

    static let dark = ThemePalette(
        colorScheme: .dark,
        housingTop: Color(hex: 0x262629),
        housingBottom: Color(hex: 0x1A1A1D),
        housingBorder: Color.white.opacity(0.11),
        wellBackground: Color(hex: 0x111114),
        wellBorder: Color.white.opacity(0.06),
        surfaceElevated: Color(hex: 0x242428),
        surfaceBorder: Color.white.opacity(0.12),
        buttonTop: Color(hex: 0x35353A),
        buttonBottom: Color(hex: 0x242428),
        buttonBorder: Color.white.opacity(0.10),
        buttonHighlight: Color.white.opacity(0.14),
        pillTrack: Color(hex: 0x151518),
        pillThumbTop: Color(hex: 0x3A3A40),
        pillThumbBottom: Color(hex: 0x2D2D32),
        textPrimary: Color(hex: 0xF5F5F7),
        textSecondary: Color(hex: 0x9C9CA3),
        textTertiary: Color(hex: 0x64646B),
        amber: Color(hex: 0xF5A623),
        stopRed: Color(hex: 0xE54858),
        stopSurface: Color(hex: 0x522127),
        dialStops: [
            .init(color: Color(hex: 0x383A40), location: 0.00),
            .init(color: Color(hex: 0x7A7E87), location: 0.10),
            .init(color: Color(hex: 0xC6CAD0), location: 0.24),
            .init(color: Color(hex: 0xF3F4F6), location: 0.49),
            .init(color: Color(hex: 0xE5E7EB), location: 0.56),
            .init(color: Color(hex: 0xB8BCC4), location: 0.76),
            .init(color: Color(hex: 0x70747D), location: 0.90),
            .init(color: Color(hex: 0x36383E), location: 1.00)
        ],
        dialTickMajor: Color(hex: 0x1D1E22),
        dialTickMedium: Color(hex: 0x3B3E45),
        dialTickMinor: Color(hex: 0x5E626B),
        dialLabel: Color(hex: 0x23252A),
        dialDeadZone: Color.black.opacity(0.32),
        heatmapEmpty: Color(hex: 0x222327),
        heatmapLevels: [
            Color(hex: 0x1D4A36),
            Color(hex: 0x266B4C),
            Color(hex: 0x329365),
            Color(hex: 0x43BA80)
        ]
    )

    static let light = ThemePalette(
        colorScheme: .light,
        housingTop: Color(hex: 0xF1F0EB),
        housingBottom: Color(hex: 0xE2E0D9),
        housingBorder: Color.black.opacity(0.09),
        wellBackground: Color(hex: 0xFAFAF7),
        wellBorder: Color.black.opacity(0.07),
        surfaceElevated: Color(hex: 0xF6F5F0),
        surfaceBorder: Color.black.opacity(0.10),
        buttonTop: Color(hex: 0xFFFFFF),
        buttonBottom: Color(hex: 0xDFDDD5),
        buttonBorder: Color.black.opacity(0.10),
        buttonHighlight: Color.white.opacity(0.85),
        pillTrack: Color(hex: 0xD6D4CC),
        pillThumbTop: Color(hex: 0xFFFFFF),
        pillThumbBottom: Color(hex: 0xEFECE4),
        textPrimary: Color(hex: 0x1C1C20),
        textSecondary: Color(hex: 0x5D5D66),
        textTertiary: Color(hex: 0x8F8F96),
        amber: Color(hex: 0xE59310),
        stopRed: Color(hex: 0xD93B4B),
        stopSurface: Color(hex: 0xF9DCE0),
        dialStops: [
            .init(color: Color(hex: 0x8D9096), location: 0.00),
            .init(color: Color(hex: 0xB8BCC2), location: 0.12),
            .init(color: Color(hex: 0xE5E7EB), location: 0.28),
            .init(color: Color(hex: 0xFFFFFF), location: 0.50),
            .init(color: Color(hex: 0xEAECEF), location: 0.65),
            .init(color: Color(hex: 0xC4C8CE), location: 0.84),
            .init(color: Color(hex: 0x8A8D94), location: 1.00)
        ],
        dialTickMajor: Color(hex: 0x1F2024),
        dialTickMedium: Color(hex: 0x45484F),
        dialTickMinor: Color(hex: 0x6F737C),
        dialLabel: Color(hex: 0x26282E),
        dialDeadZone: Color.black.opacity(0.22),
        heatmapEmpty: Color(hex: 0xE3E2DB),
        heatmapLevels: [
            Color(hex: 0xA8DFC1),
            Color(hex: 0x6DC597),
            Color(hex: 0x3EA46F),
            Color(hex: 0x227D4E)
        ]
    )

    static func forTheme(_ theme: AppTheme) -> ThemePalette {
        theme == .dark ? .dark : .light
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
