import SwiftUI

extension Color {
    // Brand colors - Amber/Coral gradient palette
    static let kanvertaAccent = Color(hex: AppConstants.Theme.defaultAccentColorHex)
    static let kanvertaCoral = Color(hex: "#FF8A65")
    static let kanvertaAmber = Color(hex: "#FFB347")
    static let kanvertaDeepNavy = Color(hex: "#1A1A2E")
    static let kanvertaDarkSurface = Color(hex: "#16213E")
    static let kanvertaLightSurface = Color(hex: "#F8F9FA")
    static let kanvertaSuccess = Color(hex: "#4CAF50")
    static let kanvertaWarning = Color(hex: "#FFC107")
    static let kanvertaError = Color(hex: "#F44336")
    static let kanvertaTeal = Color(hex: "#4ECDC4")
    static let kanvertaPurple = Color(hex: "#6C5CE7")

    static var cardBackground: Color {
        Color(.systemBackground).opacity(0.8)
    }

    static var secondaryCardBackground: Color {
        Color(.secondarySystemBackground)
    }

    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }

    static func brandGradient() -> LinearGradient {
        LinearGradient(
            colors: [kanvertaAccent, kanvertaCoral, kanvertaAmber],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func chartPositiveGradient() -> LinearGradient {
        LinearGradient(
            colors: [kanvertaSuccess.opacity(0.4), kanvertaSuccess.opacity(0.0)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static func chartNegativeGradient() -> LinearGradient {
        LinearGradient(
            colors: [kanvertaError.opacity(0.4), kanvertaError.opacity(0.0)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

// Allow using kanverta colors in foregroundStyle() etc.
extension ShapeStyle where Self == Color {
    static var kanvertaAccent: Color { .kanvertaAccent }
    static var kanvertaCoral: Color { .kanvertaCoral }
    static var kanvertaAmber: Color { .kanvertaAmber }
    static var kanvertaDeepNavy: Color { .kanvertaDeepNavy }
    static var kanvertaDarkSurface: Color { .kanvertaDarkSurface }
    static var kanvertaLightSurface: Color { .kanvertaLightSurface }
    static var kanvertaSuccess: Color { .kanvertaSuccess }
    static var kanvertaWarning: Color { .kanvertaWarning }
    static var kanvertaError: Color { .kanvertaError }
    static var kanvertaTeal: Color { .kanvertaTeal }
    static var kanvertaPurple: Color { .kanvertaPurple }
}
