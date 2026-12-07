import AppKit
import SwiftUI

/// Blinky, the eyeball mascot. Drawn in code so it can blink, squint and stretch at any size,
/// and so its iris follows the system accent color.
struct BlinkyView: View {
    enum Mood: Equatable { case idle, sleepy(Double), lookingAway, stretching, happy }

    var mood: Mood = .idle
    var size: CGFloat = 120
    var iris: Color = .accentColor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { gc, canvas in
                draw(in: &gc, side: min(canvas.width, canvas.height), pose: Pose(mood: mood, t: t))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    struct Pose {
        var lid = 0.08, lowerLid = 0.0
        var look = CGPoint.zero  // pupil offset, as a fraction of the side
        var arms = 0.0           // 0 resting, 1 straight up
        var stretch = 0.0        // body squash; positive is taller
        var lean = 0.0           // radians
        var hop = 0.0            // lift, as a fraction of the side
        var blush = false

        init(mood: Mood, t: Double) {
            switch mood {
            case .idle:
                look = CGPoint(x: 0.015 * sin(t * 0.7), y: 0.01 * sin(t * 0.45))
            case .sleepy(let s):
                lid = 0.15 + 0.5 * s
                look.y = 0.03 * s
            case .lookingAway:
                look = CGPoint(x: -0.07 + 0.015 * sin(t * 0.4), y: -0.06)
                hop = 0.008 * (1 + sin(t * 1.6))
            case .stretching:
                let s = sin(t * 2.2)
                arms = 0.7 + 0.3 * s
                stretch = 0.06 * s
                lean = 0.12 * sin(t * 1.1)
                lid = 0.2
            case .happy:
                lid = 0.04
                lowerLid = 0.17
                blush = true
                arms = 0.6 + 0.25 * sin(t * 9)
                hop = 0.035 * abs(sin(t * 4.5))
            }
            if mood != .happy { lid += (1 - lid) * Self.blink(t) }
        }

        static func blink(_ t: Double) -> Double {
            guard t > 0 else { return 0 }
            let p = t.truncatingRemainder(dividingBy: 4.6)
            return p < 0.2 ? sin(p / 0.2 * .pi) : 0
        }
    }

    private func draw(in gc: inout GraphicsContext, side s: CGFloat, pose p: Pose) {
        let ink = Color(red: 0.16, green: 0.14, blue: 0.22)
        let lidColor = Color(red: 0.98, green: 0.80, blue: 0.68)
        let line = s * 0.028
        let rx = s * 0.33 * (1 - p.stretch * 0.5), ry = s * 0.33 * (1 + p.stretch)
        let lift = p.hop * s
        let c = CGPoint(x: s * 0.5, y: s * 0.78 - ry - lift)
        let round = StrokeStyle(lineWidth: line, lineCap: .round)

        func circle(_ o: CGPoint, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: o.x - r, y: o.y - r, width: r * 2, height: r * 2)) }

        let shadowW = s * 0.44 * (1 - p.hop * 4)
        gc.fill(Path(ellipseIn: CGRect(x: s * 0.5 - shadowW / 2, y: s * 0.89, width: shadowW, height: s * 0.045)), with: .color(.black.opacity(0.12)))

        var g = gc
        g.translateBy(x: s * 0.5, y: s * 0.9)
        g.rotate(by: .radians(p.lean))
        g.translateBy(x: -s * 0.5, y: -s * 0.9)

        for side in [-1.0, 1.0] {
            let hip = CGPoint(x: c.x + side * s * 0.1, y: c.y + ry * 0.9)
            let foot = CGPoint(x: c.x + side * s * 0.12, y: s * 0.885 - lift)
            var leg = Path()
            leg.move(to: hip)
            leg.addLine(to: foot)
            g.stroke(leg, with: .color(ink), style: round)
            g.fill(Path(ellipseIn: CGRect(x: foot.x - s * 0.045 + side * s * 0.015, y: foot.y - s * 0.02, width: s * 0.09, height: s * 0.04)), with: .color(ink))

            let shoulder = CGPoint(x: c.x + side * rx * 0.93, y: c.y + ry * 0.12)
            let angle = (150 - 125 * p.arms) * .pi / 180  // measured from straight up
            let hand = CGPoint(x: shoulder.x + side * s * 0.16 * sin(angle), y: shoulder.y - s * 0.16 * cos(angle))
            var arm = Path()
            arm.move(to: shoulder)
            arm.addQuadCurve(to: hand, control: CGPoint(x: (shoulder.x + hand.x) / 2 + side * s * 0.02, y: (shoulder.y + hand.y) / 2 + s * 0.02))
            g.stroke(arm, with: .color(ink), style: round)
            g.fill(circle(hand, s * 0.028), with: .color(ink))
        }

        let body = Path(ellipseIn: CGRect(x: c.x - rx, y: c.y - ry, width: rx * 2, height: ry * 2))
        g.fill(body, with: .radialGradient(Gradient(colors: [.white, Color(white: 0.86)]),
                                           center: CGPoint(x: c.x - rx * 0.3, y: c.y - ry * 0.35), startRadius: 0, endRadius: rx * 1.5))

        var eye = g
        eye.clip(to: body)
        let ic = CGPoint(x: c.x + p.look.x * s, y: c.y + p.look.y * s + s * 0.01)
        let ir = s * 0.15
        eye.fill(circle(ic, ir), with: .color(iris))
        eye.fill(circle(ic, ir), with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.3)]), center: ic, startRadius: ir * 0.4, endRadius: ir))
        eye.stroke(circle(ic, ir), with: .color(ink.opacity(0.5)), lineWidth: line * 0.5)
        eye.fill(circle(ic, s * 0.068), with: .color(ink))
        eye.fill(circle(CGPoint(x: ic.x - s * 0.045, y: ic.y - s * 0.05), s * 0.03), with: .color(.white))
        eye.fill(circle(CGPoint(x: ic.x + s * 0.04, y: ic.y + s * 0.035), s * 0.012), with: .color(.white.opacity(0.8)))

        let left = c.x - rx - line, right = c.x + rx + line
        if p.lid > 0.01 {
            let edge = c.y - ry + 2 * ry * p.lid
            var lash = Path()
            lash.move(to: CGPoint(x: right, y: edge))
            lash.addQuadCurve(to: CGPoint(x: left, y: edge), control: CGPoint(x: c.x, y: edge + ry * 0.22))
            var lid = lash
            lid.addLine(to: CGPoint(x: left, y: c.y - ry - line))
            lid.addLine(to: CGPoint(x: right, y: c.y - ry - line))
            lid.closeSubpath()
            eye.fill(lid, with: .color(lidColor))
            eye.stroke(lash, with: .color(ink), lineWidth: line)
        }
        if p.lowerLid > 0.01 {
            let edge = c.y + ry - 2 * ry * p.lowerLid
            var lash = Path()
            lash.move(to: CGPoint(x: left, y: edge))
            lash.addQuadCurve(to: CGPoint(x: right, y: edge), control: CGPoint(x: c.x, y: edge - ry * 0.5))
            var lid = lash
            lid.addLine(to: CGPoint(x: right, y: c.y + ry + line))
            lid.addLine(to: CGPoint(x: left, y: c.y + ry + line))
            lid.closeSubpath()
            eye.fill(lid, with: .color(lidColor))
            eye.stroke(lash, with: .color(ink), lineWidth: line * 0.8)
        }
        if p.blush {
            for side in [-1.0, 1.0] {
                eye.fill(Path(ellipseIn: CGRect(x: c.x + side * rx * 0.62 - s * 0.05, y: c.y + ry * 0.5 - s * 0.025, width: s * 0.1, height: s * 0.05)),
                         with: .color(Color(red: 1, green: 0.5, blue: 0.55).opacity(0.5)))
            }
        }
        g.stroke(body, with: .color(ink), lineWidth: line)
    }
}

/// The tiny template eye in the menu bar. `lid` 0 is wide awake, 1 is asleep (paused).
enum MenuBarIcon {
    static let awake = 0.22
    static func image(lid: Double) -> NSImage {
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
            NSBezierPath(ovalIn: NSRect(x: 6.8, y: 5.6, width: 4.4, height: 4.4)).fill()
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
        return image
    }
}
