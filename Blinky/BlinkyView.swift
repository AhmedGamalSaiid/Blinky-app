import AppKit
import SwiftUI

/// Blinky, the eyeball mascot. Drawn in code so it can blink, squint and stretch at any size,
/// and so its iris follows the system accent color.
struct BlinkyView: View {
    enum Mood: Hashable { case idle, sleepy(Double), lookingAway, stretching, happy, alert, asleep }

    var mood: Mood = .idle
    var size: CGFloat = 120
    var iris: Color = .accentColor
    var drifting = true  // false leaves only the blink
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Every layer is drawn once; motion only moves layers, so nothing redraws per frame.
    var body: some View {
        let p = Pose(mood: mood)
        let size = size  // plain values for the Sendable loop closures
        let lift = (mood == .happy ? 0.036 : 0.009) * size
        ZStack {
            layer(drawShadow)
            ZStack {
                layer { drawBody(in: &$0, side: $1, pose: p) }
                ZStack {
                    layer { drawIris(in: &$0, side: $1, pose: p) }
                        .loop(!reduceMotion && drifting && p.drifts, duration: 3.5) { v, up in
                            v.offset(x: (up ? 0.016 : -0.016) * size, y: (up ? 0.009 : -0.006) * size)
                        }
                    layer { drawLid(in: &$0, side: $1, pose: p) }
                        .blinking(!reduceMotion && mood != .happy && mood != .asleep, travel: 0.72 * size)
                }
                .mask { Circle().frame(width: 0.66 * size, height: 0.66 * size).offset(y: -0.05 * size) }
                layer { drawFront(in: &$0, side: $1, pose: p) }
            }
            .loop(!reduceMotion && mood == .stretching, duration: 2.85) { v, up in
                v.rotationEffect(.degrees(up ? 7 : -7), anchor: UnitPoint(x: 0.5, y: 0.9))
            }
            .loop(!reduceMotion && (mood == .happy || mood == .lookingAway), duration: mood == .happy ? 0.23 : 1.95) { v, up in
                v.offset(y: up ? -lift : 0)
            }
        }
        .id(mood)  // restart the loops for the new mood
        .frame(width: size, height: size)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    struct Pose {
        var lid = 0.08, lowerLid = 0.0
        var look = CGPoint.zero  // pupil offset, as a fraction of the side
        var arms = 0.0           // 0 resting, 1 straight up
        var drifts = false
        var blush = false

        init(mood: Mood) {
            switch mood {
            case .idle:
                drifts = true
            case .sleepy(let s):
                lid = 0.15 + 0.5 * s
                look.y = 0.03 * s
            case .lookingAway:
                look = CGPoint(x: -0.07, y: -0.06)
                arms = 0.1
                drifts = true
            case .stretching:
                lid = 0.2
                look.y = -0.03
                arms = 1
            case .happy:
                lid = 0.03
                lowerLid = 0.17
                blush = true
                arms = 0.62
            case .alert:
                lid = 0
                look = CGPoint(x: 0.05, y: -0.04)
                arms = 0.38
            case .asleep:
                lid = 1
                look.y = 0.03
            }
        }
    }

    private func layer(_ draw: @escaping (inout GraphicsContext, CGFloat) -> Void) -> some View {
        Canvas { gc, canvas in draw(&gc, min(canvas.width, canvas.height)) }
    }

    private var ink: Color { Color(hex: 0x29243A) }
    private var lidColor: Color { Color(red: 0.98, green: 0.80, blue: 0.68) }

    private func circle(_ o: CGPoint, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: o.x - r, y: o.y - r, width: r * 2, height: r * 2)) }

    private func ball(_ s: CGFloat) -> Path { circle(CGPoint(x: s * 0.5, y: s * 0.45), s * 0.33) }

    private func drawShadow(in gc: inout GraphicsContext, side s: CGFloat) {
        let w = s * (mood == .happy ? 0.38 : 0.44)
        gc.fill(Path(ellipseIn: CGRect(x: s * 0.5 - w / 2, y: s * 0.89, width: w, height: s * 0.045)), with: .color(.black.opacity(0.12)))
    }

    private func drawBody(in g: inout GraphicsContext, side s: CGFloat, pose p: Pose) {
        let r = s * 0.33
        let c = CGPoint(x: s * 0.5, y: s * 0.45)
        let round = StrokeStyle(lineWidth: s * 0.028, lineCap: .round)
        for side in [-1.0, 1.0] {
            let hip = CGPoint(x: c.x + side * s * 0.1, y: c.y + r * 0.9)
            let foot = CGPoint(x: c.x + side * s * 0.12, y: s * 0.885)
            var leg = Path()
            leg.move(to: hip)
            leg.addLine(to: foot)
            g.stroke(leg, with: .color(ink), style: round)
            g.fill(Path(ellipseIn: CGRect(x: foot.x - s * 0.045 + side * s * 0.015, y: foot.y - s * 0.02, width: s * 0.09, height: s * 0.04)), with: .color(ink))

            let shoulder = CGPoint(x: c.x + side * r * 0.93, y: c.y + r * 0.12)
            let angle = (150 - 125 * p.arms) * .pi / 180  // measured from straight up
            let hand = CGPoint(x: shoulder.x + side * s * 0.16 * sin(angle), y: shoulder.y - s * 0.16 * cos(angle))
            var arm = Path()
            arm.move(to: shoulder)
            arm.addQuadCurve(to: hand, control: CGPoint(x: (shoulder.x + hand.x) / 2 + side * s * 0.02, y: (shoulder.y + hand.y) / 2 + s * 0.02))
            g.stroke(arm, with: .color(ink), style: round)
            g.fill(circle(hand, s * 0.028), with: .color(ink))
        }

        g.fill(ball(s), with: .radialGradient(Gradient(colors: [.white, Color(white: 0.86)]),
                                              center: CGPoint(x: c.x - r * 0.3, y: c.y - r * 0.35), startRadius: 0, endRadius: r * 1.5))
    }

    private func drawIris(in eye: inout GraphicsContext, side s: CGFloat, pose p: Pose) {
        let line = s * 0.028
        let ic = CGPoint(x: s * (0.5 + p.look.x), y: s * (0.46 + p.look.y))
        let ir = s * 0.15
        eye.fill(circle(ic, ir), with: .color(iris))
        eye.fill(circle(ic, ir), with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.3)]), center: ic, startRadius: ir * 0.4, endRadius: ir))
        eye.stroke(circle(ic, ir), with: .color(ink.opacity(0.5)), lineWidth: line * 0.5)
        eye.fill(circle(ic, s * 0.068), with: .color(ink))
        eye.fill(circle(CGPoint(x: ic.x - s * 0.045, y: ic.y - s * 0.05), s * 0.03), with: .color(.white))
        eye.fill(circle(CGPoint(x: ic.x + s * 0.04, y: ic.y + s * 0.035), s * 0.012), with: .color(.white.opacity(0.8)))

    }

    private func drawLid(in eye: inout GraphicsContext, side s: CGFloat, pose p: Pose) {
        let line = s * 0.028, r = s * 0.33
        let c = CGPoint(x: s * 0.5, y: s * 0.45)
        let left = c.x - r - line, right = c.x + r + line
        // Drawn even when open (above the eye), so a blink can slide it down.
        let edge = c.y - r + 2 * r * p.lid
        var lash = Path()
        lash.move(to: CGPoint(x: right, y: edge))
        lash.addQuadCurve(to: CGPoint(x: left, y: edge), control: CGPoint(x: c.x, y: edge + r * 0.22))
        var lid = lash
        lid.addLine(to: CGPoint(x: left, y: edge - s))
        lid.addLine(to: CGPoint(x: right, y: edge - s))
        lid.closeSubpath()
        eye.fill(lid, with: .color(lidColor))
        if p.lid > 0.01 { eye.stroke(lash, with: .color(ink), lineWidth: line) }
        guard mood == .asleep else { return }
        // Shut eye with lashes, matching the paused menu bar icon.
        var shut = Path()
        shut.move(to: CGPoint(x: s * 0.3, y: s * 0.48))
        shut.addCurve(to: CGPoint(x: s * 0.7, y: s * 0.48), control1: CGPoint(x: s * 0.4, y: s * 0.6), control2: CGPoint(x: s * 0.6, y: s * 0.6))
        for (x, y) in [(0.38, 0.55), (0.5, 0.57), (0.62, 0.55)] {
            shut.move(to: CGPoint(x: s * x, y: s * y))
            shut.addLine(to: CGPoint(x: s * (x + (x - 0.5) * 0.25), y: s * (y + 0.07)))
        }
        eye.stroke(shut, with: .color(ink), style: StrokeStyle(lineWidth: line, lineCap: .round))
    }

    private func drawFront(in gc: inout GraphicsContext, side s: CGFloat, pose p: Pose) {
        let line = s * 0.028, r = s * 0.33
        let c = CGPoint(x: s * 0.5, y: s * 0.45)
        let left = c.x - r - line, right = c.x + r + line
        var eye = gc
        eye.clip(to: ball(s))
        if p.lowerLid > 0.01 {
            let edge = c.y + r - 2 * r * p.lowerLid
            var lash = Path()
            lash.move(to: CGPoint(x: left, y: edge))
            lash.addQuadCurve(to: CGPoint(x: right, y: edge), control: CGPoint(x: c.x, y: edge - r * 0.5))
            var lid = lash
            lid.addLine(to: CGPoint(x: right, y: c.y + r + line))
            lid.addLine(to: CGPoint(x: left, y: c.y + r + line))
            lid.closeSubpath()
            eye.fill(lid, with: .color(lidColor))
            eye.stroke(lash, with: .color(ink), lineWidth: line * 0.8)
        }
        if p.blush {
            for side in [-1.0, 1.0] {
                eye.fill(Path(ellipseIn: CGRect(x: c.x + side * r * 0.62 - s * 0.05, y: c.y + r * 0.5 - s * 0.025, width: s * 0.1, height: s * 0.05)),
                         with: .color(Color(red: 1, green: 0.5, blue: 0.55).opacity(0.5)))
            }
        }
        gc.stroke(ball(s), with: .color(ink), lineWidth: line)
    }
}

private extension View {
    /// Swings between two states for ever while `on`; otherwise rests in the `false` state, or untouched.
    @ViewBuilder func loop<V: View>(_ on: Bool, duration: Double,
                                    _ apply: @escaping @Sendable (PlaceholderContentView<Self>, Bool) -> V) -> some View {
        if on {
            phaseAnimator([false, true], content: apply) { _ in .easeInOut(duration: duration) }
        } else {
            self
        }
    }

    /// A 200 ms blink every 4.6 s (M12).
    @ViewBuilder func blinking(_ on: Bool, travel: CGFloat) -> some View {
        if on {
            phaseAnimator([false, true]) { view, shut in
                view.offset(y: shut ? travel : 0)
            } animation: { shut in
                shut ? .linear(duration: 0.1).delay(4.4) : .linear(duration: 0.1)
            }
        } else {
            self
        }
    }
}

/// The tiny template eye in the menu bar. `lid` 0 is wide awake, 1 is asleep (paused).
enum MenuBarIcon {
    static let awake = 0.22

    /// Six steps from awake to sleepy across the cycle; paused is shut.
    static func lid(progress: Double, paused: Bool) -> Double {
        paused ? 1 : awake + Double(Int(progress * 6)) * 0.09
    }

    private static var cache: [[Double]: NSImage] = [:]

    /// `glance` looks down toward the peek during the last 10 seconds.
    static func image(lid: Double, glance: Bool = false) -> NSImage {
        let key = [lid, glance ? 1 : 0]
        if let cached = cache[key] { return cached }
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.set()
            if lid >= 0.99 {
                let shut = NSBezierPath()
                shut.move(to: NSPoint(x: 3, y: 8))
                shut.curve(to: NSPoint(x: 15, y: 8), controlPoint1: NSPoint(x: 6, y: 12.5), controlPoint2: NSPoint(x: 12, y: 12.5))
                for (x, y) in [(5.5, 10.6), (9.0, 11.4), (12.5, 10.6)] {
                    shut.move(to: NSPoint(x: x, y: y))
                    shut.line(to: NSPoint(x: x + (x - 9) * 0.25, y: y + 2.6))
                }
                shut.lineWidth = 1.6
                shut.lineCapStyle = .round
                shut.stroke()
                return true
            }
            // A tiny Blinky: round eye on two stubby legs.
            let legs = NSBezierPath()
            for (hip, foot) in [(7.0, 6.0), (11.0, 12.0)] {
                legs.move(to: NSPoint(x: hip, y: 12.5))
                legs.line(to: NSPoint(x: foot, y: 16.5))
                legs.move(to: NSPoint(x: foot - (hip < 9 ? 1.6 : 0), y: 16.5))
                legs.line(to: NSPoint(x: foot + (hip < 9 ? 0 : 1.6), y: 16.5))
            }
            legs.lineWidth = 1.3
            legs.lineCapStyle = .round
            legs.stroke()
            let ball = NSRect(x: 3.25, y: 1.25, width: 11.5, height: 11.5)
            let eye = NSBezierPath(ovalIn: ball)
            eye.lineWidth = 1.5
            eye.stroke()
            NSBezierPath(ovalIn: NSRect(x: glance ? 5.4 : 6.8, y: glance ? 6.4 : 5.6, width: 4.4, height: 4.4)).fill()
            NSGraphicsContext.saveGraphicsState()
            eye.addClip()
            let edge = ball.minY + ball.height * lid
            NSRect(x: 0, y: edge, width: 18, height: 1.2).fill(using: .clear)  // gap so the lid reads apart from the pupil
            NSRect(x: 0, y: 0, width: 18, height: edge).fill()
            NSGraphicsContext.restoreGraphicsState()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Blinky"
        cache[key] = image
        return image
    }
}
