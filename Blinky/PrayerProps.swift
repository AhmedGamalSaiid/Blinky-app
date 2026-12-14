import SwiftUI

// What Blinky wears and carries in the prayer scenes. Each piece is drawn around its own origin (the ball's centre,
// or the hand) in hundredths of Blinky's size, and once: everything that moves is an offset, an angle or a mask.

private let ink = Color(hex: 0x29243A)

/// A canvas with its origin in the middle, in hundredths of Blinky's size.
func propLayer(_ unit: CGFloat, _ width: CGFloat, _ height: CGFloat, _ draw: @escaping (inout GraphicsContext) -> Void) -> some View {
    Canvas { g, size in
        g.translateBy(x: size.width / 2, y: size.height / 2)
        g.scaleBy(x: unit, y: unit)
        draw(&g)
    }
    .frame(width: width * unit, height: height * unit)
}

private func line(_ points: (CGFloat, CGFloat)...) -> Path {
    Path { p in p.addLines(points.map { CGPoint(x: $0.0, y: $0.1) }) }
}

/// Close-fitting rounded cap. Origin is the centre of Blinky's ball.
struct PrayerCap: View {
    let unit: CGFloat

    var body: some View {
        propLayer(unit, 64, 88) { g in
            let cloth = Path { p in
                p.move(to: CGPoint(x: -27.5, y: -19.5))
                p.addCurve(to: CGPoint(x: 0, y: -39.5), control1: CGPoint(x: -28, y: -32), control2: CGPoint(x: -20, y: -39.5))
                p.addCurve(to: CGPoint(x: 27.5, y: -19.5), control1: CGPoint(x: 20, y: -39.5), control2: CGPoint(x: 28, y: -32))
                p.addQuadCurve(to: CGPoint(x: -27.5, y: -19.5), control: CGPoint(x: 0, y: -25.5))
                p.closeSubpath()
            }
            let thread = Color(hex: 0x4E8FA3)
            g.fill(cloth, with: .color(Color(hex: 0xFBF4E6)))
            var inside = g
            inside.clip(to: cloth)
            inside.fill(Path { p in
                p.move(to: CGPoint(x: 30, y: -45))
                p.addLine(to: CGPoint(x: 30, y: -15))
                p.addLine(to: CGPoint(x: 14, y: -15))
                p.addQuadCurve(to: CGPoint(x: 8, y: -45), control: CGPoint(x: 22, y: -32))
            }, with: .color(Color(hex: 0xE7DBC3, 0.75)))
            inside.stroke(Path { p in
                p.move(to: CGPoint(x: -11, y: -29.5))
                p.addQuadCurve(to: CGPoint(x: 0, y: -39.5), control: CGPoint(x: -9, y: -36))
                p.addQuadCurve(to: CGPoint(x: 11, y: -29.5), control: CGPoint(x: 9, y: -36))
            }, with: .color(Color(hex: 0xD8C9AB)), lineWidth: 1.1)
            inside.stroke(Path { p in
                p.move(to: CGPoint(x: -29, y: -26.5))
                p.addQuadCurve(to: CGPoint(x: 29, y: -26.5), control: CGPoint(x: 0, y: -33))
            }, with: .color(thread), lineWidth: 1.3)
            for x in [-22, -14.7, -7.35, 0, 7.35, 14.7, 22] as [CGFloat] {
                let y = -26.4 + x * x / 150
                var stitch = line((x, y - 2), (x + 2.2, y), (x, y + 2), (x - 2.2, y))
                stitch.closeSubpath()
                inside.fill(stitch, with: .color(thread))
            }
            g.stroke(cloth, with: .color(ink), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
        }
    }
}

/// Bead string with a tassel, hanging from the hand. It sways, and one bead at a time passes the fingers (M25).
struct PrayerBeads: View {
    let unit: CGFloat
    let moving: Bool

    private nonisolated enum Step: CaseIterable { case rest, pass, follow }

    var body: some View {
        ZStack {
            propLayer(unit, 30, 80) { g in
                g.stroke(Path { $0.addLines(BeadString.points) }, with: .color(ink), lineWidth: 0.8)
                let gold = GraphicsContext.Shading.color(Color(hex: 0xD99A2B))
                for x in [-2.4, -0.8, 0.8, 2.4] as [CGFloat] {
                    g.stroke(line((x * 0.3, 30.5), (x, 38)), with: gold, style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                }
                let knot = Path(roundedRect: CGRect(x: -1.5, y: 25.5, width: 3, height: 5.8), cornerRadius: 1.5)
                g.fill(knot, with: gold)
                g.stroke(knot, with: .color(ink), lineWidth: 0.6)
            }
            if moving {
                // After `follow` every bead sits where its neighbour was, so going back to `rest` can't be seen.
                PhaseAnimator(Step.allCases) { step in
                    beads(pass: step == .rest ? 0 : 1, follow: step == .follow ? 1 : 0)
                } animation: { step in
                    switch step {
                    case .rest: nil
                    case .pass: .easeInOut(duration: 0.45).delay(1.25)
                    case .follow: .easeInOut(duration: 0.6).delay(0.1)
                    }
                }
            } else {
                beads(pass: 0, follow: 0)
            }
        }
        .loop(moving, duration: 1.95) { v, up in v.rotationEffect(.degrees(up ? 5 : -5)) }
    }

    private func beads(pass: Double, follow: Double) -> some View {
        ZStack {  // PhaseAnimator would stack them in a column
            ForEach(0..<BeadString.count, id: \.self) { i in
                Bead(unit: unit)
                    .modifier(BeadString(bead: i, unit: unit, pass: pass, follow: follow))
            }
        }
    }
}

/// A view of its own, so a new step in the loop moves the beads without redrawing them.
private struct Bead: View {
    let unit: CGFloat

    var body: some View {
        propLayer(unit, 5, 5) { g in
            let bead = Path(ellipseIn: CGRect(x: -1.95, y: -1.95, width: 3.9, height: 3.9))
            g.fill(bead, with: .color(Color(hex: 0xA65F2E)))
            g.stroke(bead, with: .color(ink), lineWidth: 0.6)
            g.fill(Path(ellipseIn: CGRect(x: -1.15, y: -1.15, width: 1.1, height: 1.1)), with: .color(Color(hex: 0xF3CDA0)))
        }
    }
}

/// Places one bead on the drop-shaped loop. Beads sit at even distances, with bare string at the fingers.
private nonisolated struct BeadString: GeometryEffect {
    let bead: Int
    let unit: CGFloat
    var pass: Double    // bead 0 goes over the top to the free place at the end
    var follow: Double  // then the rest slide up by one
    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(pass, follow) }
        set { (pass, follow) = (newValue.first, newValue.second) }
    }

    static let count = 13
    static let points: [CGPoint] = (0...240).map { i in
        let a = Double(i) / 240 * 2 * .pi
        return CGPoint(x: 8.6 * sin(a) * sin(a / 2), y: 25 * (1 - cos(a)) / 2)
    }
    private static let lengths: [Double] = zip(points, points.dropFirst()).reduce(into: [0]) { $0.append($0.last! + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y)) }
    private static let gap = 4.5
    private static let spacing = (lengths.last! - 2 * gap) / Double(count)

    private static func point(_ distance: Double) -> CGPoint {
        let total = lengths.last!
        let d = (distance + total).truncatingRemainder(dividingBy: total)
        let i = max(1, lengths.firstIndex { $0 >= d } ?? 240)
        let f = (d - lengths[i - 1]) / (lengths[i] - lengths[i - 1])
        return CGPoint(x: points[i - 1].x + f * (points[i].x - points[i - 1].x), y: points[i - 1].y + f * (points[i].y - points[i - 1].y))
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let d = bead == 0 ? Self.gap - pass * 2 * Self.gap - follow * Self.spacing : Self.gap + (Double(bead) - follow) * Self.spacing
        let p = Self.point(d)
        return ProjectionTransform(CGAffineTransform(translationX: p.x * unit, y: p.y * unit))
    }
}

/// Prayer mat held by its roll. `open` 1 hangs fully open and shows one plain arch.
struct PrayerMat: View {
    let unit: CGFloat
    var open: Double

    private static let height = 33.0

    var body: some View {
        let cloth = Color(hex: 0x2F6E8C), deep = Color(hex: 0x235670), gold = Color(hex: 0xF2D9A0)
        ZStack {
            propLayer(unit, 60, 90) { g in
                for i in 0..<9 {
                    let x = -6.6 + CGFloat(i) * 2.65
                    g.stroke(line((x, 33), (x, 36)), with: .color(gold), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                }
                let mat = Path(CGRect(x: -8, y: -8, width: 24, height: 41))
                g.fill(mat, with: .color(cloth))
                g.stroke(mat, with: .color(ink), lineWidth: 1.2)
                g.stroke(Path(CGRect(x: -5.8, y: -8, width: 19.6, height: 38.6)), with: .color(gold), lineWidth: 0.9)
                let arch = Path { p in
                    p.move(to: CGPoint(x: -2.6, y: 28.4))
                    p.addLine(to: CGPoint(x: -2.6, y: 18))
                    p.addQuadCurve(to: CGPoint(x: 4, y: 7.5), control: CGPoint(x: -2.4, y: 12.5))
                    p.addQuadCurve(to: CGPoint(x: 10.6, y: 18), control: CGPoint(x: 10.4, y: 12.5))
                    p.addLine(to: CGPoint(x: 10.6, y: 28.4))
                    p.closeSubpath()
                }
                g.fill(arch, with: .color(deep))
                g.stroke(arch, with: .color(gold), style: StrokeStyle(lineWidth: 1.3, lineJoin: .round))
            }
            .offset(y: (open - 1) * Self.height * unit)
            .mask { Rectangle().frame(width: 60 * unit, height: 45 * unit).offset(y: 22.5 * unit) }

            propLayer(unit, 60, 30) { g in
                let r = 6.4
                let roll = Path(roundedRect: CGRect(x: -8, y: -r, width: 24, height: 2 * r), cornerRadius: 1.5)
                g.fill(roll, with: .color(cloth))
                g.fill(Path(CGRect(x: -7.2, y: r * 0.35, width: 23, height: r * 0.5)), with: .color(deep))
                g.stroke(roll, with: .color(ink), lineWidth: 1.4)
                for x in [-4.6, 10.8] as [CGFloat] { g.stroke(line((x, -r + 0.8), (x, r - 0.8)), with: .color(gold), lineWidth: 1.3) }
                let end = Path(ellipseIn: CGRect(x: 16 - r * 0.5, y: -r, width: r, height: 2 * r))
                g.fill(end, with: .color(gold))
                g.stroke(end, with: .color(ink), lineWidth: 1.4)
                g.stroke(Path { p in
                    p.addLines((0...24).map { i in
                        let a = Double(i) / 24 * 3.4 * .pi, k = 0.1 + 0.55 * Double(i) / 24
                        return CGPoint(x: 16 + cos(a) * k * r * 0.5, y: sin(a) * k * r)
                    })
                }, with: .color(cloth), lineWidth: 0.9)
            }
            .scaleEffect(y: 1 - 0.34 * open)  // the roll gets thinner as the mat leaves it
        }
    }
}
