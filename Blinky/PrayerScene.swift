import SwiftUI

/// Which picture goes with a prayer reminder, or with the answer to one.
struct PrayerScene: Hashable {
    enum Kind: String, CaseIterable { case adhan, checkIn, lastCall, prayed, notYet }

    var kind: Kind
    var prayer: Prayer
    var isJumuah = false
    var isRamadan = false

    init(_ kind: Kind, _ window: PrayerWindow) {
        self.kind = kind
        prayer = window.prayer
        isJumuah = window.isJumuah
        isRamadan = Self.isRamadan(window)
    }

    init(step: PrayerStep, _ window: PrayerWindow) {
        switch step {
        case .adhan: self.init(.adhan, window)
        case .checkIn: self.init(.checkIn, window)
        case .lastCall: self.init(.lastCall, window)
        }
    }

    /// The Islamic day starts at sunset, so Maghrib and Isha already belong to the next one.
    /// By the Umm al-Qura calendar: where Ramadan follows a local sighting, the lantern can be a day off.
    private static func isRamadan(_ w: PrayerWindow) -> Bool {
        var gregorian = Calendar(identifier: .gregorian), hijri = Calendar(identifier: .islamicUmmAlQura)
        gregorian.timeZone = .gmt
        hijri.timeZone = .gmt
        var day = w.day
        day.hour = w.prayer == .maghrib || w.prayer == .isha ? 36 : 12
        return gregorian.date(from: day).map { hijri.component(.month, from: $0) == 9 } ?? false
    }

    /// Where the sun or moon is on its arc, 0…1. At Fajr and Maghrib the sun is below the horizon: only its glow shows.
    var sun: Double? {
        let places: (Double, Double, Double)
        switch prayer {
        case .dhuhr, .isha: places = (0.5, 0.6, 0.88)
        case .asr: places = (0.72, 0.8, 0.93)
        case .fajr, .maghrib: return nil
        }
        return kind == .adhan ? places.0 : kind == .lastCall ? places.2 : places.1
    }
    var sunBefore: Double? {
        var earlier = self
        earlier.kind = .checkIn
        return kind == .lastCall ? earlier.sun : sun
    }
}

/// A prayer reminder's picture, 320 × 180 pt, with 20 pt more landscape on both sides for the card's spring (M23–M28).
struct PrayerSceneView: View {
    let scene: PrayerScene

    static let size = CGSize(width: 320, height: 180)
    static let bleed: CGFloat = 20

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var act: Act

    init(scene: PrayerScene) {
        self.scene = scene
        _act = State(initialValue: Act(opening: scene.kind))
    }

    /// Everything that moves. Each cue changes a few values and SwiftUI carries the layers there.
    struct Act {
        var blinky = BlinkyView.Outfit()
        var x = 0.0, y = 0.0  // points; x is away from the mosque
        var rise = 0.0, arrived = 0.0
        var glow = 0.0, door = 0.0
        var lanterns = 0      // how many are lit
    }

    var body: some View {
        let rtl = Font.isArabic
        let sky = PrayerSky.of(scene.prayer, dark: scheme == .dark)
        ZStack {
            ZStack {
                PrayerBackdrop(sky: sky, prayer: scene.prayer, arc: scene.sun != nil)
                if let from = scene.sunBefore, let to = scene.sun, let color = sky.sun {
                    PrayerSun(color: color, moon: scene.prayer == .isha, rtl: rtl)
                        .modifier(OnArc(t: from + (to - from) * act.arrived))
                }
                PrayerHill(x: 120, y: 222, width: 520, height: 188, color: sky.far)
                if scene.kind == .adhan { AdhanRings(still: reduceMotion, scale: mosqueScale).offset(x: 88 - 160 - 49 * mosqueScale, y: 140 - 90 - 84 * mosqueScale) }
                mosque(sky)
                PrayerHill(x: 120, y: 234, width: 520, height: 188, color: sky.far)
                PrayerHill(x: 235, y: 236, width: 600, height: 192, color: sky.near)
                if scene.kind == .adhan {
                    Path { $0.addLines([CGPoint(x: 96, y: 140), CGPoint(x: 104, y: 140), CGPoint(x: 128, y: 156), CGPoint(x: 94, y: 156)]) }
                        .fill(Color(hex: 0xFFE3A6, 0.5))
                        .frame(width: Self.size.width, height: Self.size.height)
                        .opacity(act.door)
                }
            }
            .scaleEffect(x: rtl ? -1 : 1)  // the landscape mirrors; Blinky's hands and the moon don't
            if scene.isRamadan {
                Lantern(lit: true)
                    .scaleEffect(2.3, anchor: .top)
                    .loop(!reduceMotion, duration: 1.95) { v, up in v.rotationEffect(.degrees(up ? 3 : -3), anchor: .top) }
                    .offset(x: rtl ? 30 : -30, y: -78)
            }
            BlinkyView(size: 118, outfit: act.blinky)
                .offset(x: (rtl ? -1 : 1) * (54 + act.x), y: 25.8 + act.y)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .mask { Rectangle().padding(.horizontal, -Self.bleed) }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
        .task {
            if reduceMotion {
                act = Act(resting: scene.kind)
                return
            }
            let start = ContinuousClock.now
            for cue in Self.cues(scene.kind, toMosque: rtl ? 1 : -1) {
                try? await Task.sleep(until: start + .seconds(cue.at), clock: .continuous)
                if Task.isCancelled { return }
                withAnimation(cue.animation) { cue.change(&act) }
            }
        }
    }

    private var mosqueScale: Double { scene.isJumuah ? 1.12 : 1 }

    private func mosque(_ sky: PrayerSky) -> some View {
        ZStack {
            MosqueWalls(colors: sky.mosque)
            if scene.kind == .adhan { MosqueLight(door: true).opacity(act.door) }
            if scene.kind != .adhan {
                MosqueLight(door: false)
                    .loop(!reduceMotion && scene.kind == .lastCall, duration: 1.95) { v, up in v.opacity(up ? 1 : 0.78) }
                    .opacity(act.glow)
            }
            if scene.isJumuah || (scene.kind == .adhan && scene.prayer == .maghrib) {
                LanternString(lit: scene.isJumuah ? 4 : act.lanterns)
            }
        }
        .scaleEffect(mosqueScale, anchor: UnitPoint(x: 0.5, y: 0.5))  // the canvases' middle is the middle of its base
        .offset(x: 88 - 160, y: 140 - 90 + (1 - act.rise) * 118)
    }

    // MARK: Cues

    struct Cue {
        let at: Double
        let animation: Animation
        let change: (inout Act) -> Void
        init(_ at: Double, _ animation: Animation, _ change: @escaping (inout Act) -> Void) { (self.at, self.animation, self.change) = (at, animation, change) }
    }

    /// `toMosque` is −1 when the mosque is on the viewer's left. In order of time; everything has arrived by 1.2 s.
    static func cues(_ kind: PrayerScene.Kind, toMosque m: Double) -> [Cue] {
        func inOut(_ d: Double) -> Animation { .easeInOut(duration: d) }
        let settle = inOut(Motion.settle)
        let rise = Cue(0.15, Motion.outExpo(0.9)) { $0.rise = 1 }
        let pop = Cue(0.3, Motion.pop) { $0.y = 0 }

        switch kind {
        case .adhan:
            return [
                rise,
                Cue(0.3, inOut(0.9)) { $0.x = 0 },
                Cue(0.3, inOut(0.18).repeatCount(5)) { $0.blinky.stride = 1 },
                Cue(0.3, inOut(0.09).repeatCount(9)) { $0.blinky.bob = 1 },
                Cue(0.3, inOut(Motion.base)) { $0.blinky.look = CGPoint(x: m * 0.05, y: 0); $0.blinky.capLift = 0.026 },
                Cue(1.2, inOut(Motion.fast)) { $0.blinky.stride = 0; $0.blinky.bob = 0 },
                Cue(1.2, Motion.lid) { $0.blinky.capLift = 0 },
                Cue(1.2, inOut(0.9)) { $0.door = 1 },
                Cue(1.3, settle) { $0.lanterns = 1 },
                Cue(1.35, settle) { $0.blinky.look = CGPoint(x: m * 0.085, y: -0.07) },
                Cue(1.65, settle) { $0.lanterns = 2 },
                Cue(2.0, settle) { $0.lanterns = 3 },
                Cue(2.35, settle) { $0.lanterns = 4 },
                Cue(2.75, settle) { $0.blinky.look = .zero },
                Cue(3.4, .linear(duration: 0.1)) { $0.blinky.lid = 1 },
                Cue(3.5, .linear(duration: 0.1)) { $0.blinky.lid = 0 },
            ]
        case .checkIn:  // asks once: twice would be nagging
            return [
                rise, pop,
                Cue(1.3, settle) { $0.blinky.matArm = 25; $0.blinky.matOpen = 0.58; $0.blinky.smile = 1 },
                Cue(1.3, inOut(Motion.panel)) { $0.blinky.lean = 5 },
                Cue(2.45, settle) { $0.blinky.matArm = 0; $0.blinky.matOpen = 0.42 },
                Cue(2.9, inOut(Motion.panel)) { $0.blinky.lean = 2.75 },
            ]
        case .lastCall:
            return [
                rise, pop,
                Cue(0.3, Motion.outExpo(0.9)) { $0.arrived = 1 },
                Cue(0.3, inOut(0.9)) { $0.glow = 1 },
                Cue(0.75, settle) { $0.blinky.matArm = 20; $0.blinky.matOpen = 1 },
            ]
        case .prayed:
            return [
                rise, pop,
                Cue(0.9, settle) { $0.blinky.lid = 1 },
                Cue(1.0, inOut(0.9)) { $0.glow = 1 },
                Cue(1.23, inOut(Motion.quick)) { $0.blinky.lashes = 1; $0.blinky.blush = 1 },
                Cue(2.1, inOut(0.9)) { $0.glow = 0.35 },
                Cue(2.2, inOut(Motion.quick)) { $0.blinky.lashes = 0 },
                Cue(2.2, settle) { $0.blinky.lid = 0 },
                Cue(2.45, settle) { $0.blinky.smile = 1 },
            ]
        case .notYet:
            return [
                rise, pop,
                Cue(0.8, inOut(Motion.snappy)) { $0.nod(1) },
                Cue(1.1, inOut(Motion.snappy)) { $0.nod(0) },
                Cue(1.45, inOut(Motion.snappy)) { $0.nod(0.7) },
                Cue(1.75, inOut(Motion.snappy)) { $0.nod(0) },
                Cue(2.1, inOut(Motion.panel)) { $0.blinky.tuck = 1 },
                Cue(2.4, settle) { $0.blinky.smile = 1 },
            ]
        }
    }
}

extension PrayerSceneView.Act {
    /// Before the first cue.
    init(opening kind: PrayerScene.Kind) {
        blinky.holding = kind != .adhan
        blinky.blinks = kind == .checkIn || kind == .lastCall  // the others close the eye themselves
        if kind == .adhan {
            x = 110
            blinky.stride = -1
        } else {
            y = 125
        }
    }

    /// The still picture for Reduce Motion.
    init(resting kind: PrayerScene.Kind) {
        blinky.holding = kind != .adhan
        (rise, arrived, door, lanterns) = (1, 1, 1, 4)
        switch kind {
        case .adhan: break
        case .checkIn:
            blinky.matArm = 15
            blinky.matOpen = 0.52
            blinky.lean = 5
            blinky.smile = 1
        case .lastCall:
            glow = 1
            blinky.matArm = 20
            blinky.matOpen = 1
        case .prayed:
            glow = 0.8
            blinky.lid = 1
            blinky.lashes = 1
            blinky.blush = 1
        case .notYet:
            blinky.tuck = 1
            blinky.smile = 1
        }
    }

    mutating func nod(_ amount: Double) {
        blinky.nod = amount
        blinky.look.y = 0.05 * amount
        blinky.lid = 0.16 * amount
    }
}

// MARK: - Colours

struct PrayerSky: Equatable {
    struct Walls: Equatable { let wall, shade, dome, domeShade, window: UInt32 }

    let top, bottom: UInt32
    var glow: UInt32?
    let far, near: UInt32
    let mosque: Walls
    let cloud, stars: Double
    var sun: UInt32?
    var lightTrack = false

    private static let day = Walls(wall: 0xFBF1DE, shade: 0xE8D8BB, dome: 0x8FA6D8, domeShade: 0x7790C6, window: 0x8B7E86)
    private static let dim = Walls(wall: 0xC9C3BE, shade: 0xA9A3A6, dome: 0x6F84B4, domeShade: 0x5C71A2, window: 0x4B4658)
    private static let dusk = Walls(wall: 0xEFD9CB, shade: 0xD2B5AF, dome: 0x8089BE, domeShade: 0x6A73AB, window: 0x6B5A72)
    private static let night = Walls(wall: 0x8E95B8, shade: 0x737BA2, dome: 0x5A6BA3, domeShade: 0x4A5A90, window: 0x30365A)
    private static let deep = Walls(wall: 0x737BA0, shade: 0x5D658B, dome: 0x4B5B90, domeShade: 0x3D4C7E, window: 0x252B4A)

    /// Dark appearance turns the light down but keeps the time of day: noon never looks like night.
    static func of(_ prayer: Prayer, dark: Bool) -> PrayerSky {
        switch (prayer, dark) {
        case (.fajr, false): PrayerSky(top: 0x5B6DB0, bottom: 0xF6CDB9, glow: 0xFFC59A, far: 0x6FA890, near: 0x5C957D, mosque: dusk, cloud: 0.25, stars: 0.6)
        case (.fajr, true): PrayerSky(top: 0x1E2750, bottom: 0x8A6F8F, glow: 0xD98F78, far: 0x34604F, near: 0x294E41, mosque: night, cloud: 0.08, stars: 0.8)
        case (.dhuhr, false): PrayerSky(top: 0x9ED1FF, bottom: 0xE3F3FF, far: 0x8FD19E, near: 0x7BC48C, mosque: day, cloud: 0.8, stars: 0, sun: 0xFFC85C, lightTrack: true)
        case (.dhuhr, true): PrayerSky(top: 0x2C5687, bottom: 0x7FA6C6, far: 0x467F60, near: 0x386B50, mosque: dim, cloud: 0.16, stars: 0, sun: 0xF5CE7C)
        case (.asr, false): PrayerSky(top: 0xA3CDEB, bottom: 0xFFEBC4, glow: 0xFFDF9E, far: 0x9CCB8B, near: 0x86BC7C, mosque: day, cloud: 0.65, stars: 0, sun: 0xFFB84D, lightTrack: true)
        case (.asr, true): PrayerSky(top: 0x375577, bottom: 0xB59A7A, glow: 0xD9A968, far: 0x54794F, near: 0x446743, mosque: dim, cloud: 0.14, stars: 0, sun: 0xF2B765)
        case (.maghrib, false): PrayerSky(top: 0x7A6DB5, bottom: 0xFFB48C, glow: 0xFF9E66, far: 0x6E9577, near: 0x5B8267, mosque: dusk, cloud: 0.25, stars: 0.15)
        case (.maghrib, true): PrayerSky(top: 0x2A2552, bottom: 0xA2607A, glow: 0xE08A5E, far: 0x39584A, near: 0x2D483D, mosque: night, cloud: 0.08, stars: 0.45)
        case (.isha, false): PrayerSky(top: 0x1B2442, bottom: 0x3A4675, far: 0x2E5D4B, near: 0x244A3C, mosque: night, cloud: 0.07, stars: 0.75, sun: 0xF2EBD8)
        case (.isha, true): PrayerSky(top: 0x10162C, bottom: 0x28325A, far: 0x22473A, near: 0x1A382E, mosque: deep, cloud: 0.05, stars: 0.75, sun: 0xE6DFCB)
        }
    }
}

// MARK: - Landscape, drawn in the scene's 320 × 180 points

/// A canvas over the scene and its bleed, drawing in scene points.
private func landLayer(_ draw: @escaping (inout GraphicsContext) -> Void) -> some View {
    Canvas { g, _ in
        g.translateBy(x: PrayerSceneView.bleed, y: 0)
        draw(&g)
    }
    .frame(width: PrayerSceneView.size.width + 2 * PrayerSceneView.bleed, height: PrayerSceneView.size.height)
}

private func disc(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
    Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
}

private struct PrayerBackdrop: View {
    let sky: PrayerSky
    let prayer: Prayer
    let arc: Bool

    var body: some View {
        landLayer { g in
            g.fill(Path(CGRect(x: -20, y: 0, width: 360, height: 180)),
                   with: .linearGradient(Gradient(colors: [Color(hex: sky.top), Color(hex: sky.bottom)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 144)))
            if sky.stars > 0 {
                for (x, y, r) in [(66, 22, 1), (128, 14, 0.8), (150, 46, 0.7), (208, 14, 1), (232, 34, 0.8), (272, 16, 1.1), (300, 48, 0.8), (18, 48, 0.8)] as [(Double, Double, Double)] {
                    g.fill(disc(x, y, r, r), with: .color(.white.opacity(sky.stars)))
                }
            }
            if let glow = sky.glow {
                var flat = g  // a round gradient, squashed onto the horizon
                flat.translateBy(x: prayer == .fajr ? 130 : 235, y: prayer == .asr ? 140 : 138)
                flat.scaleBy(x: 1, y: prayer == .asr ? 0.35 : 0.39)
                flat.fill(disc(0, 0, 170, 170), with: .radialGradient(Gradient(colors: [Color(hex: glow, 0.95), Color(hex: glow, 0)]), center: .zero, startRadius: 0, endRadius: 170))
            }
            var cloud = Path(roundedRect: CGRect(x: 128, y: 39, width: 40, height: 10), cornerRadius: 5)
            cloud = cloud.union(Path(roundedRect: CGRect(x: 138, y: 34, width: 19, height: 12), cornerRadius: 6))
            cloud.addPath(Path(roundedRect: CGRect(x: 262, y: 30, width: 26, height: 7.5), cornerRadius: 3.75))
            g.fill(cloud, with: .color(.white.opacity(sky.cloud)))
            if arc {
                let track = Path { p in
                    p.move(to: CGPoint(x: 24, y: 128))
                    p.addQuadCurve(to: CGPoint(x: 296, y: 128), control: CGPoint(x: 160, y: -80))
                }
                g.stroke(track, with: .color(sky.lightTrack ? Color(hex: 0x29243A, 0.25) : .white.opacity(0.3)),
                         style: StrokeStyle(lineWidth: 1.3, lineCap: .round, dash: [0.8, 5.2]))
            }
        }
    }
}

private struct PrayerHill: View {
    let x, y, width, height: Double
    let color: UInt32
    var body: some View { landLayer { $0.fill(disc(x, y, width / 2, height / 2), with: .color(Color(hex: color))) } }
}

private struct PrayerSun: View {
    let color: UInt32
    let moon: Bool
    let rtl: Bool

    var body: some View {
        Canvas { g, _ in
            g.translateBy(x: 28, y: 28)
            g.fill(disc(0, 0, 28, 28), with: .radialGradient(Gradient(colors: [Color(hex: color, 0.55), Color(hex: color, 0)]), center: .zero, startRadius: 0, endRadius: 28))
            guard moon else { return g.fill(disc(0, 0, 9, 9), with: .color(Color(hex: color))) }
            if rtl { g.scaleBy(x: -1, y: 1) }  // undoes the landscape's mirroring: a young moon is lit on its right
            g.rotate(by: .degrees(20))
            g.fill(disc(0, 0, 9, 9).subtracting(disc(-5.3, 0, 8.8, 8.8)), with: .color(Color(hex: color)))
        }
        .frame(width: 56, height: 56)
    }
}

private nonisolated struct OnArc: GeometryEffect {
    var t: Double
    var animatableData: Double {
        get { t }
        set { t = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        let u = 1 - t
        return ProjectionTransform(CGAffineTransform(translationX: 24 + 272 * t - 160, y: u * u * 128 - 160 * u * t + t * t * 128 - 90))
    }
}

/// Soft light rings from the minaret: the adhan, seen instead of heard (M24).
private struct AdhanRings: View {
    let still: Bool
    let scale: Double
    @State private var spreading = false

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                Canvas { g, _ in
                    g.stroke(disc(55, 55, 50, 50), with: .color(Color(hex: 0xFFD98A, 0.5)), lineWidth: 4.5)
                    g.stroke(disc(55, 55, 50, 50), with: .color(Color(hex: 0xFFF6DC, 0.95)), lineWidth: 1.8)
                }
                .frame(width: 110, height: 110)
                .modifier(Spreading(f: still ? [0.15, 0.4, 0.65][i] : spreading ? 1 : 0))
                .animation(still ? nil : .linear(duration: 2.4).repeatForever(autoreverses: false).delay(1.2 + 0.8 * Double(i)), value: spreading)
            }
        }
        .onAppear { spreading = true }
    }

    private struct Spreading: ViewModifier, Animatable {
        var f: Double
        nonisolated var animatableData: Double {
            get { f }
            set { f = newValue }
        }
        func body(content: Content) -> some View {
            content
                .scaleEffect(0.12 + 0.88 * (1 - (1 - f) * (1 - f)))
                .opacity(min(1, f / 0.15) * (1 - f))
        }
    }
}

// MARK: - Mosque: simple and generic. Never a real one, and no writing on it.

/// A canvas whose middle is the middle of the mosque's base.
private func mosqueLayer(_ draw: @escaping (inout GraphicsContext) -> Void) -> some View {
    Canvas { g, _ in
        g.translateBy(x: 75, y: 125)
        draw(&g)
    }
    .frame(width: 150, height: 250)
}

private func arch(_ x: Double, _ base: Double, _ w: Double, _ h: Double) -> Path {
    Path { p in
        p.move(to: CGPoint(x: x - w / 2, y: base))
        p.addLine(to: CGPoint(x: x - w / 2, y: base - h + w * 0.62))
        p.addQuadCurve(to: CGPoint(x: x, y: base - h), control: CGPoint(x: x - w / 2, y: base - h + w * 0.2))
        p.addQuadCurve(to: CGPoint(x: x + w / 2, y: base - h + w * 0.62), control: CGPoint(x: x + w / 2, y: base - h + w * 0.2))
        p.addLine(to: CGPoint(x: x + w / 2, y: base))
        p.closeSubpath()
    }
}

private enum Opening {
    static let door = arch(12, 0, 14, 28)
    static let windows = [arch(-22, -11, 8, 16), arch(-6, -11, 8, 16), arch(30, -11, 8, 16), arch(46, -11, 8, 16), arch(-49, -52, 4, 9), arch(-49, -30, 4, 9)]
}

private struct MosqueWalls: View {
    let colors: PrayerSky.Walls

    var body: some View {
        mosqueLayer { g in
            let wall = GraphicsContext.Shading.color(Color(hex: colors.wall)), shade = GraphicsContext.Shading.color(Color(hex: colors.shade))
            let dome = GraphicsContext.Shading.color(Color(hex: colors.dome)), domeShade = GraphicsContext.Shading.color(Color(hex: colors.domeShade))
            func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0) -> Path { Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r) }
            func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

            g.fill(box(-55, -78, 12, 90), with: wall)
            g.fill(box(-47, -78, 4, 90), with: shade)
            g.fill(box(-53, -92, 8, 14), with: wall)
            g.fill(box(-48, -92, 3, 14), with: shade)
            g.fill(box(-58.5, -80, 19, 4, 1.5), with: shade)
            finial(&g, -49, -104, 0.8)
            g.fill(Path { p in
                p.move(to: point(-55, -92))
                p.addQuadCurve(to: point(-49, -105), control: point(-54.5, -99))
                p.addQuadCurve(to: point(-43, -92), control: point(-43.5, -99))
            }, with: dome)
            g.fill(Path { p in
                p.move(to: point(-49, -105))
                p.addQuadCurve(to: point(-43, -92), control: point(-43.5, -99))
                p.addLine(to: point(-47, -92))
                p.addQuadCurve(to: point(-49, -105), control: point(-46, -99))
            }, with: domeShade)

            g.fill(box(-12, -46, 48, 10), with: shade)
            finial(&g, 12, -83, 1)
            g.fill(Path { p in
                p.move(to: point(-13, -45))
                p.addCurve(to: point(12, -84), control1: point(-20, -62), control2: point(-2, -74))
                p.addCurve(to: point(37, -45), control1: point(26, -74), control2: point(44, -62))
            }, with: dome)
            g.fill(Path { p in
                p.move(to: point(12, -84))
                p.addCurve(to: point(37, -45), control1: point(26, -74), control2: point(44, -62))
                p.addLine(to: point(24, -45))
                p.addCurve(to: point(12, -84), control1: point(30, -60), control2: point(24, -73))
            }, with: domeShade)

            g.fill(box(-33, -37, 90, 50), with: wall)
            g.fill(box(-35, -40, 94, 4.5, 1.5), with: shade)
            g.fill(arch(12, 0, 24, 36), with: shade)
            for opening in Opening.windows + [Opening.door] { g.fill(opening, with: .color(Color(hex: colors.window))) }
        }
    }

    /// A crescent with its horns up, the same when mirrored.
    private func finial(_ g: inout GraphicsContext, _ x: Double, _ y: Double, _ s: Double) {
        var f = g
        f.translateBy(x: x, y: y)
        f.scaleBy(x: s, y: s)
        let gold = GraphicsContext.Shading.color(Color(hex: 0xD9A441))
        f.fill(Path(CGRect(x: -0.8, y: -6.5, width: 1.6, height: 7.5)), with: gold)
        f.fill(disc(0, -11, 5.2, 5.2).subtracting(disc(0, -13.4, 4.1, 4.1)), with: gold)
    }
}

/// Warm light in the door alone, or in every window.
private struct MosqueLight: View {
    let door: Bool

    var body: some View {
        mosqueLayer { g in
            if !door { for window in Opening.windows { g.fill(window, with: .color(Color(hex: 0xFFCB6B))) } }
            g.fill(Opening.door, with: .color(Color(hex: 0xFFD98F)))
            if door { halo(&g, 12, -8, 25) } else { for x in [-22.0, -6, 12, 30, 46] { halo(&g, x, -18, 17) } }
        }
    }
}

private func halo(_ g: inout GraphicsContext, _ x: Double, _ y: Double, _ r: Double) {
    g.fill(disc(x, y, r, r), with: .radialGradient(Gradient(colors: [Color(hex: 0xFFC766, 0.6), Color(hex: 0xFFC766, 0)]),
                                                  center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r))
}

private struct LanternString: View {
    let lit: Int

    var body: some View {
        ZStack {
            mosqueLayer { g in
                g.stroke(Path { p in
                    p.move(to: CGPoint(x: -43, y: -70))
                    p.addQuadCurve(to: CGPoint(x: 12, y: -50), control: CGPoint(x: -14, y: -28))
                    p.addQuadCurve(to: CGPoint(x: 58, y: -40), control: CGPoint(x: 38, y: -30))
                }, with: .color(Color(hex: 0x29243A, 0.45)), lineWidth: 0.8)
            }
            ForEach(Array([(-31.0, -56.5), (-13, -47), (31, -42), (47, -38.5)].enumerated()), id: \.offset) { i, at in
                Lantern(lit: i < lit).offset(x: at.0, y: at.1 + 6)
            }
        }
    }
}

/// A small lantern hanging from the middle of its frame's top half. Its light is a layer of its own.
private struct Lantern: View {
    let lit: Bool

    var body: some View {
        ZStack {
            Canvas { g, _ in
                g.translateBy(x: 13, y: 7)
                g.fill(Path(CGRect(x: -0.4, y: -7, width: 0.8, height: 9)), with: .color(Color(hex: 0x29243A)))
                g.fill(Path { $0.addLines([(-2.6, 4), (0, 1.6), (2.6, 4), (3.4, 8), (2, 11), (-2, 11), (-3.4, 8)].map { CGPoint(x: $0.0, y: $0.1) }) }, with: .color(Color(hex: 0x8A6A4A)))
            }
            Canvas { g, _ in
                g.translateBy(x: 13, y: 7)
                halo(&g, 0, 6, 13)
                g.fill(Path { $0.addLines([(-2, 4.6), (2, 4.6), (2.6, 8), (1.5, 10.2), (-1.5, 10.2), (-2.6, 8)].map { CGPoint(x: $0.0, y: $0.1) }) }, with: .color(Color(hex: 0xFFE2A0)))
            }
            .opacity(lit ? 1 : 0)
        }
        .frame(width: 26, height: 26)
    }
}
