import AppKit
import SwiftUI

extension Color {
    init(hex: UInt32, _ opacity: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }

    private static func themed(_ light: Color, _ dark: Color) -> Color {
        Color(nsColor: NSColor(name: nil) {
            NSColor($0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
        })
    }

    static let ink = themed(Color(hex: 0x29243A), Color(hex: 0xF4F6FF))
    static let inkSoft = themed(Color(hex: 0x4A4560), Color(hex: 0xBAC2DA))
    static let glass = themed(.white.opacity(0.6), .white.opacity(0.12))
    static let glassEdge = themed(Color(hex: 0x29243A, 0.12), .white.opacity(0.18))
    static let glassHover = themed(.white.opacity(0.85), .white.opacity(0.2))
    static let glassPressed = themed(.white.opacity(0.45), .white.opacity(0.08))
}

/// Motion tokens from docs/redesign/motion-spec.md.
enum Motion {
    static let quick = 0.12, fast = 0.15, base = 0.2, snappy = 0.3, settle = 0.45, panel = 0.6
    static func outExpo(_ d: Double) -> Animation { .timingCurve(0.16, 1, 0.3, 1, duration: d) }
    static func outBack(_ d: Double) -> Animation { .timingCurve(0.34, 1.56, 0.64, 1, duration: d) }
    static func inExpo(_ d: Double) -> Animation { .timingCurve(0.7, 0, 0.84, 0, duration: d) }
    static let peekWidth = Animation.spring(response: 0.42, dampingFraction: 0.72)
    static let pop = Animation.spring(response: 0.5, dampingFraction: 0.65)
    static let lid = Animation.spring(response: 0.3, dampingFraction: 0.6)
}
