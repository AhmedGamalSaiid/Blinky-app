import AppKit
import SwiftUI

/// Arabic uses the thmanyah sans typeface bundled in Fonts/; English keeps the system font.
/// If the font files are missing (they are git-ignored), Font.custom falls back to the system font.
extension Font {
    static let isArabic = Bundle.main.preferredLocalizations.first == "ar"

    static func registerBundledFonts() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "otf", subdirectory: nil) ?? []
        CTFontManagerRegisterFontURLs(urls as CFArray, .process, false, nil)
    }

    static func thmanyah(_ weight: Weight) -> String {
        switch weight {
        case .semibold, .bold, .heavy, .black: "thmanyahsans-Bold"
        case .medium: "thmanyahsans-Medium"
        default: "thmanyahsans-Regular"
        }
    }

    static func blinky(_ size: CGFloat, _ weight: Weight = .regular, design: Design = .rounded) -> Font {
        isArabic ? .custom(thmanyah(weight), size: size) : .system(size: size, weight: weight, design: design)
    }

    /// Default for views that don't set a font (Form rows): Arabic only, so English stays untouched.
    static var arabicBody: Font? { isArabic ? .custom(thmanyah(.regular), size: 13) : nil }
}
