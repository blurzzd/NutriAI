import SwiftUI
import UIKit

/// Original NutriAI Design System: Botanical Emerald & Slate.
/// Supports adaptive Light and Dark appearance natively via UIColor dynamic providers.
enum NutriTheme {
    static let primary = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.17, green: 0.77, blue: 0.54, alpha: 1.0)
            : UIColor(red: 0.08, green: 0.50, blue: 0.37, alpha: 1.0)
    })

    static let primarySoft = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.17, green: 0.77, blue: 0.54, alpha: 0.16)
            : UIColor(red: 0.08, green: 0.50, blue: 0.37, alpha: 0.10)
    })

    static let canvas = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.055, green: 0.067, blue: 0.060, alpha: 1.0)
            : UIColor(red: 0.965, green: 0.970, blue: 0.962, alpha: 1.0)
    })

    static let surface = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.10, green: 0.12, blue: 0.11, alpha: 1.0)
            : UIColor.white
    })

    static let surfaceElevated = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.14, green: 0.17, blue: 0.15, alpha: 1.0)
            : UIColor(red: 0.94, green: 0.955, blue: 0.945, alpha: 1.0)
    })

    static let border = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.08)
            : UIColor.black.withAlphaComponent(0.06)
    })

    static let proteinColor = Color(red: 0.22, green: 0.53, blue: 0.95)
    static let carbsColor = Color(red: 0.93, green: 0.62, blue: 0.14)
    static let fatColor = Color(red: 0.88, green: 0.38, blue: 0.35)
    static let waterColor = Color(red: 0.13, green: 0.66, blue: 0.88)
    static let fiberColor = Color(red: 0.25, green: 0.70, blue: 0.45)
    static let sugarColor = Color(red: 0.76, green: 0.40, blue: 0.82)
    static let warningColor = Color(red: 0.90, green: 0.45, blue: 0.15)
    static let dangerColor = Color(red: 0.86, green: 0.24, blue: 0.24)

    static let cornerRadiusLarge: CGFloat = 22
    static let cornerRadiusMedium: CGFloat = 16
    static let cornerRadiusSmall: CGFloat = 12
}
