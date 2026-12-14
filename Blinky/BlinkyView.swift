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
    var cap = false
    var outfit: Outfit?  // prayer scenes: what Blinky carries, and each part's place
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Every layer is drawn once; motion only moves layers, so nothing redraws per frame.
    var body: some View {
        let p = Pose(mood: mood)
        let size = size  // plain values for the Sendable loop closures
        let lift = (mood == .happy ? 0.036 : 0.009) * size
        ZStack {
            layer(drawShadow)
            ZStack {
                if let outfit {
                    limbs(outfit)
                    layer(drawBall)
                } else {
                    layer { drawBody(in: &$0, side: $1, pose: p) }
                }
                ZStack {
                    layer { drawIris(in: &$0, side: $1, pose: p) }
                        .loop(!reduceMotion && drifting && p.drifts, duration: 3.5) { v, up in
                            v.offset(x: (up ? 0.016 : -0.016) * size, y: (up ? 0.009 : -0.006) * size)
                        }
                        .offset(x: (outfit?.look.x ?? 0) * size, y: (outfit?.look.y ?? 0) * size)
                    layer { drawLid(in: &$0, side: $1, pose: p) }
                        .background { Rectangle().fill(lidColor).offset(y: 1 - size) }  // the canvas cuts the lid off at its top edge
                        .blinking(!reduceMotion && mood != .happy && mood != .asleep && outfit?.blinks != false, travel: 0.72 * size)
                        .offset(y: (outfit?.lid ?? 0) * 0.66 * size)
                    if let outfit {
                        layer(drawShutEye).opacity(outfit.lashes)
                        layer { drawLowerLid(in: &$0, side: $1, amount: 0.12) }.offset(y: (1 - outfit.smile) * 0.2 * size)
                        layer(drawBlush).opacity(outfit.blush)
                    }
                }
                .mask { Circle().frame(width: 0.66 * size, height: 0.66 * size).offset(y: -0.05 * size) }
                layer { drawFront(in: &$0, side: $1, pose: p) }
                if cap || outfit != nil {
                    PrayerCap(unit: size / 100)
                        .offset(y: (-0.05 - (outfit?.capLift ?? 0)) * size)
                        .transition(.offset(y: -0.14 * size).combined(with: .opacity))
                }
            }
            .scaleEffect(x: 1 + 0.025 * (outfit?.nod ?? 0), y: 1 - 0.05 * (outfit?.nod ?? 0), anchor: UnitPoint(x: 0.5, y: 0.885))
            .rotationEffect(.degrees(outfit?.lean ?? 0), anchor: UnitPoint(x: 0.5, y: 0.9))
            .offset(y: -0.018 * (outfit?.bob ?? 0) * size)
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

    /// Where each part is in a prayer scene. Only offsets, angles and opacities, so moving one redraws nothing.
    /// Distances are fractions of the size. The cap's brim ends above the pupil even when `look` is all the way up.
    struct Outfit {
        var holding = true       // beads and mat
        var blinks = true
        var look = CGPoint.zero
        var lid = 0.0            // 1 slides the upper lid shut
        var lashes = 0.0, smile = 0.0, blush = 0.0
        var lean = 0.0           // degrees
        var nod = 0.0, bob = 0.0
        var stride = 0.0         // −1…1, the legs' swing while walking
        var capLift = 0.0
        var matArm = 0.0         // degrees above its resting place
        var matOpen = 0.42       // 0 rolled up, 1 hanging open
        var tuck = 0.0           // 1 is under the arm
    }

    /// Legs and arms as their own layers. Beads go in the viewer's left hand, Blinky's right, in both languages.
    private func limbs(_ o: Outfit) -> some View {
        let u = size / 100
        return ForEach([-1.0, 1.0], id: \.self) { side in
            layer { drawLeg(in: &$0, side: $1, on: side) }
                .rotationEffect(.degrees(17 * side * o.stride), anchor: UnitPoint(x: 0.5 + side * 0.1, y: 0.75))
            let raised = !o.holding ? 0 : side < 0 ? 0.36 : 0.3
            let hand = Self.hand(side, raised: raised)
            let turn = side > 0 ? -o.matArm + 15 * o.tuck : 0
            ZStack {
                layer { drawArm(in: &$0, side: $1, on: side, raised: raised) }
                Group {
                    if o.holding && side < 0 {
                        PrayerBeads(unit: u, moving: !reduceMotion).rotationEffect(.degrees(-o.lean))
                    } else if o.holding {
                        PrayerMat(unit: u, open: o.matOpen * (1 - o.tuck))
                            .rotationEffect(.degrees(4 + 4 * o.tuck - turn))
                            .offset(x: -7 * o.tuck * u, y: -7.5 * o.tuck * u)
                    }
                }
                .offset(x: (hand.x - 0.5) * size, y: (hand.y - 0.5) * size)
                layer { g, s in g.fill(circle(CGPoint(x: hand.x * s, y: hand.y * s), s * 0.028), with: .color(ink)) }
            }
            .rotationEffect(.degrees(turn), anchor: UnitPoint(x: 0.5 + side * 0.307, y: 0.49))
        }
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
        for side in [-1.0, 1.0] {
            drawLeg(in: &g, side: s, on: side)
            drawArm(in: &g, side: s, on: side, raised: p.arms)
        }
        drawBall(in: &g, side: s)
    }

    private func drawLeg(in g: inout GraphicsContext, side s: CGFloat, on side: Double) {
        let foot = CGPoint(x: s * (0.5 + side * 0.12), y: s * 0.885)
        var leg = Path()
        leg.move(to: CGPoint(x: s * (0.5 + side * 0.1), y: s * (0.45 + 0.33 * 0.9)))
        leg.addLine(to: foot)
        g.stroke(leg, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.028, lineCap: .round))
        g.fill(Path(ellipseIn: CGRect(x: foot.x - s * 0.045 + side * s * 0.015, y: foot.y - s * 0.02, width: s * 0.09, height: s * 0.04)), with: .color(ink))
    }

    /// Where a hand ends up, as a fraction of the side.
    private static func hand(_ side: Double, raised: Double) -> CGPoint {
        let angle = (150 - 125 * raised) * .pi / 180  // measured from straight up
        return CGPoint(x: 0.5 + side * (0.33 * 0.93 + 0.16 * sin(angle)), y: 0.45 + 0.33 * 0.12 - 0.16 * cos(angle))
    }

    private func drawArm(in g: inout GraphicsContext, side s: CGFloat, on side: Double, raised: Double) {
        let shoulder = CGPoint(x: s * (0.5 + side * 0.33 * 0.93), y: s * (0.45 + 0.33 * 0.12))
        let at = Self.hand(side, raised: raised)
        let hand = CGPoint(x: at.x * s, y: at.y * s)
        var arm = Path()
        arm.move(to: shoulder)
        arm.addQuadCurve(to: hand, control: CGPoint(x: (shoulder.x + hand.x) / 2 + side * s * 0.02, y: (shoulder.y + hand.y) / 2 + s * 0.02))
        g.stroke(arm, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.028, lineCap: .round))
        g.fill(circle(hand, s * 0.028), with: .color(ink))
    }

    private func drawBall(in g: inout GraphicsContext, side s: CGFloat) {
        let r = s * 0.33
        let c = CGPoint(x: s * 0.5, y: s * 0.45)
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
        if mood == .asleep { drawShutEye(in: &eye, side: s) }
    }

    /// Shut eye with lashes, matching the paused menu bar icon.
    private func drawShutEye(in eye: inout GraphicsContext, side s: CGFloat) {
        var shut = Path()
        shut.move(to: CGPoint(x: s * 0.3, y: s * 0.48))
        shut.addCurve(to: CGPoint(x: s * 0.7, y: s * 0.48), control1: CGPoint(x: s * 0.4, y: s * 0.6), control2: CGPoint(x: s * 0.6, y: s * 0.6))
        for (x, y) in [(0.38, 0.55), (0.5, 0.57), (0.62, 0.55)] {
            shut.move(to: CGPoint(x: s * x, y: s * y))
            shut.addLine(to: CGPoint(x: s * (x + (x - 0.5) * 0.25), y: s * (y + 0.07)))
        }
        eye.stroke(shut, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.028, lineCap: .round))
    }

    private func drawFront(in gc: inout GraphicsContext, side s: CGFloat, pose p: Pose) {
        var eye = gc
        eye.clip(to: ball(s))
        if p.lowerLid > 0.01 { drawLowerLid(in: &eye, side: s, amount: p.lowerLid) }
        if p.blush { drawBlush(in: &eye, side: s) }
        gc.stroke(ball(s), with: .color(ink), lineWidth: s * 0.028)
    }

    private func drawLowerLid(in eye: inout GraphicsContext, side s: CGFloat, amount: Double) {
        let line = s * 0.028, r = s * 0.33
        let c = CGPoint(x: s * 0.5, y: s * 0.45)
        let left = c.x - r - line, right = c.x + r + line
        let edge = c.y + r - 2 * r * amount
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

    private func drawBlush(in eye: inout GraphicsContext, side s: CGFloat) {
        let r = s * 0.33
        for side in [-1.0, 1.0] {
            eye.fill(Path(ellipseIn: CGRect(x: s * 0.5 + side * r * 0.62 - s * 0.05, y: s * 0.45 + r * 0.5 - s * 0.025, width: s * 0.1, height: s * 0.05)),
                     with: .color(Color(red: 1, green: 0.5, blue: 0.55).opacity(0.5)))
        }
    }
}

extension View {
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
    @ViewBuilder fileprivate func blinking(_ on: Bool, travel: CGFloat) -> some View {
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
