import SwiftUI

/// The Horizon landscape: a sun travels a dotted arc over two hills. Laid out in a 1280 × 800
/// reference space and scaled to fill, keeping the bottom edge (SVG `xMidYMax slice`).
struct HorizonScene: View {
    var progress = 0.35
    var dark = false
    var rtl = false
    var wash = false
    var marks = 0
    var done = false
    var rise = 1.0
    var sunScale = 1.0
    var arc = true
    var still = false
    var arcDrop = 0.0  // lowers the arc and sun, so wide short crops still show them

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = 0.0

    static let size = CGSize(width: 1280, height: 800)

    /// Point at `t` on the arc `M 150 420 Q 640 60 1130 420`.
    nonisolated static func sunPoint(_ t: Double) -> CGPoint {
        let u = 1 - t
        return CGPoint(x: u * u * 150 + 2 * u * t * 640 + t * t * 1130,
                       y: u * u * 420 + 2 * u * t * 60 + t * t * 420)
    }

    var body: some View {
        GeometryReader { geo in
            let scale = max(geo.size.width / Self.size.width, geo.size.height / Self.size.height)
            ZStack(alignment: .topLeading) {
                sky
                world.scaleEffect(x: rtl ? -1 : 1)
            }
            .frame(width: Self.size.width, height: Self.size.height)
            .scaleEffect(scale, anchor: .bottom)
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .clipped()
        .environment(\.layoutDirection, .leftToRight)  // mirroring is `rtl`'s job
        .accessibilityHidden(true)
        .onAppear {
            guard !still, !reduceMotion else { return }
            withAnimation(.linear(duration: 80).repeatForever(autoreverses: false)) { drift = 1 }
        }
    }

    private var sky: some View {
        let top = Color(hex: dark ? 0x1B2442 : 0x9ED1FF), bottom = Color(hex: dark ? 0x3A4675 : 0xE3F3FF)
        return LinearGradient(stops: [.init(color: top.opacity(wash ? 0.94 : 1), location: 0),
                                      .init(color: bottom.opacity(wash ? 0.8 : 1), location: 0.62),
                                      .init(color: bottom.opacity(wash ? 0.45 : 1), location: 1)],
                              startPoint: .top, endPoint: .bottom)
    }

    private var world: some View {
        let t = done ? 1 : min(max(progress, 0), 1)
        let sun = Color(hex: dark ? 0xF2EBD8 : 0xFFC85C)
        let track = dark ? Color.white.opacity(0.3) : Color(hex: 0x29243A, 0.25)
        let cloud = Color.white.opacity(dark ? 0.07 : 0.8)
        let sunR = done ? 30.0 : 22, glowR = done ? 120.0 : 70

        return ZStack(alignment: .topLeading) {
            if dark {
                ForEach([(180, 120, 1.6), (420, 70, 1.2), (760, 140, 1.4), (1010, 90, 1.8), (1180, 200, 1.2), (560, 230, 1.0), (300, 260, 1.3)], id: \.0) { x, y, r in
                    dot(CGPoint(x: x, y: y), r, .white.opacity(0.75))
                }
            }
            ZStack(alignment: .topLeading) {
                Capsule(style: .circular).frame(width: 150, height: 40).offset(y: 130)
                Capsule(style: .circular).frame(width: 70, height: 40).offset(x: 38, y: 112)
            }
            .foregroundStyle(cloud)
            .compositingGroup()
            .modifier(CloudDrift(phase: drift, start: 0.25))
            Capsule(style: .circular).fill(cloud).frame(width: 96, height: 28).offset(y: 250)
                .modifier(CloudDrift(phase: drift, start: 0.6875))

            Group {
                ZStack(alignment: .topLeading) {
                    SunArc(t: 1).stroke(track, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [2, 12]))
                    SunArc(t: t).stroke(sun, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .opacity(t > 0.01 ? 0.55 : 0)
                    ForEach(Array(stride(from: 1, to: marks, by: 1)), id: \.self) { i in
                        dot(Self.sunPoint(Double(i) / Double(marks)), 5, track)
                    }
                    ZStack {
                        Circle().fill(RadialGradient(colors: [sun.opacity(0.55), sun.opacity(0)], center: .center, startRadius: 0, endRadius: glowR))
                            .frame(width: glowR * 2, height: glowR * 2)
                        Circle().fill(sun).frame(width: sunR * 2, height: sunR * 2)
                    }
                    .frame(width: 240, height: 240)
                    .scaleEffect(sunScale)
                    .opacity(min(1, sunScale * 1.5))
                    .offset(x: -120, y: -120)
                    .modifier(AlongArc(t: t))
                }
                .offset(y: arcDrop)
            }
            .opacity(arc ? 1 : 0)

            ZStack(alignment: .topLeading) {
                ellipse(640, 1010, 900, 330, Color(hex: dark ? 0x2E5D4B : 0x8FD19E))
                RoundedRectangle(cornerRadius: 3).fill(Color(hex: 0x7A5A44)).frame(width: 8, height: 24).offset(x: 206, y: 698)
                dot(CGPoint(x: 210, y: 688), 18, Color(hex: dark ? 0x3E8A5E : 0x4FA868))
            }
            .offset(y: (1 - rise) * 170)
            ellipse(1060, 1000, 520, 250, Color(hex: dark ? 0x244A3C : 0x7BC48C))
                .offset(y: (1 - rise) * 230)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
    }

    private func ellipse(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ color: Color) -> some View {
        Ellipse().fill(color).frame(width: rx * 2, height: ry * 2).offset(x: cx - rx, y: cy - ry)
    }

    private func dot(_ c: CGPoint, _ r: Double, _ color: Color) -> some View {
        ellipse(c.x, c.y, r, r, color)
    }
}

/// The part of the sun's arc from its start to `t`.
private nonisolated struct SunArc: Shape {
    var t: Double
    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: HorizonScene.sunPoint(0))
        p.addQuadCurve(to: HorizonScene.sunPoint(t), control: CGPoint(x: 150 + 490 * t, y: 420 - 360 * t))
        return p
    }
}

// shortcut: SwiftUI evaluates these transforms per frame (no redraw); move to CAKeyframeAnimation if Instruments objects.
private nonisolated struct AlongArc: GeometryEffect {
    var t: Double
    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let p = HorizonScene.sunPoint(t)
        return ProjectionTransform(CGAffineTransform(translationX: p.x, y: p.y))
    }
}

/// Crosses a cloud from x −200 to 1480; `start` is where on that run it begins.
private nonisolated struct CloudDrift: GeometryEffect {
    var phase: Double
    var start: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let f = (phase + start).truncatingRemainder(dividingBy: 1)
        return ProjectionTransform(CGAffineTransform(translationX: -200 + 1680 * f, y: 0))
    }
}

#Preview("Light") { HorizonScene().frame(width: 640, height: 400) }
#Preview("Dark") { HorizonScene(dark: true).frame(width: 640, height: 400) }
#Preview("RTL") { HorizonScene(rtl: true).frame(width: 640, height: 400) }
#Preview("Wash, stretch") { HorizonScene(wash: true, marks: 5).frame(width: 640, height: 400) }
#Preview("Done") { HorizonScene(done: true).frame(width: 640, height: 400) }
