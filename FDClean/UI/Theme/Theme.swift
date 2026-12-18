import SwiftUI

enum FDTheme {
    // Soft graphite dark mode matching FD Clean Android
    static let background = Color(hex: 0x0E1014)
    static let surface = Color(hex: 0x151820)
    static let surfaceVariant = Color(hex: 0x1C202B)
    static let surfaceElevated = Color(hex: 0x232836)
    static let outline = Color(hex: 0x2E3546)

    static let textPrimary = Color(hex: 0xF3F5F9)
    static let textSecondary = Color(hex: 0x9EA7BA)
    static let textMuted = Color(hex: 0x6F788C)

    // Brand accents (warm coral-orange matching app icon + crisp electric blue CTA)
    static let brandOrange = Color(hex: 0xFD781E)
    static let brandCoral = Color(hex: 0xFE4029)
    static let brandPrimary = Color(hex: 0x5EA8FF)
    static let brandPrimaryContainer = Color(hex: 0x162C4A)

    // Category color-coding
    static let blurAccent = Color(hex: 0xFFA94D)
    static let blurContainer = Color(hex: 0x2A1F13)

    static let duplicatesAccent = Color(hex: 0x9B8AFB)
    static let duplicatesContainer = Color(hex: 0x1E1A34)

    static let screenshotsAccent = Color(hex: 0x2DD4BF)
    static let screenshotsContainer = Color(hex: 0x112927)

    static let exposureAccent = Color(hex: 0xFB7185)
    static let exposureContainer = Color(hex: 0x2D161E)

    // Semantic feedback
    static let successGreen = Color(hex: 0x34D399)
    static let successGreenContainer = Color(hex: 0x102A22)
    static let bestShotGold = Color(hex: 0xFBBF24)
    static let bestShotContainer = Color(hex: 0x2B2311)
    static let dangerRed = Color(hex: 0xF87171)
    static let dangerRedContainer = Color(hex: 0x31171A)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
