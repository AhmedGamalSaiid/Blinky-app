import AppKit
import SwiftUI

/// Full-screen break overlay, one blurred panel per display.
final class OverlayController {
    private var windows: [NSWindow] = []
    var isShowing: Bool { !windows.isEmpty }

    func show(model: AppModel) {
        guard windows.isEmpty else { return }
        for screen in NSScreen.screens {
            let panel = KeyPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.setFrame(screen.frame, display: false)
            panel.level = .screenSaver
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.isReleasedWhenClosed = false

            let blur = NSVisualEffectView()
            blur.material = .fullScreenUI
            blur.blendingMode = .behindWindow
            blur.state = .active
            let host = NSHostingView(rootView: OverlayView(model: model).blinkyLanguage())
            host.frame = blur.bounds
            host.autoresizingMask = [.width, .height]
            blur.addSubview(host)
            panel.contentView = blur

            panel.alphaValue = 0
            panel.orderFrontRegardless()
            if screen == NSScreen.main { panel.makeKey() }  // so Esc reaches the Skip button
            windows.append(panel)
        }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.6
            windows.forEach { $0.animator().alphaValue = 1 }
        }
    }

    func hide(then done: @escaping @MainActor () -> Void) {
        let closing = windows
        windows = []
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.6
            closing.forEach { $0.animator().alphaValue = 0 }
        }, completionHandler: {
            MainActor.assumeIsolated {
                closing.forEach { $0.orderOut(nil) }
                done()
            }
        })
    }
}

/// Closes the bubble on the first click, even though the panel never becomes key.
final class PeekPanel: NSPanel {
    var onClick: () -> Void = {}
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown { onClick() } else { super.sendEvent(event) }
    }
}

/// Borderless panels can't take keyboard focus unless they say so.
final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

struct OverlayView: View {
    let model: AppModel

    var body: some View {
        if let s = model.session {
            BreakScreen(session: s, closing: model.overlayClosing, snooze: model.snooze, skip: model.skip)
        }
    }

    static func clock(_ remaining: TimeInterval, long: Bool) -> String {
        let s = Int(remaining.rounded(.up))
        return long ? String(format: "%d:%02d", s / 60, s % 60) : "\(s)"
    }

    static func titleSize(_ title: String) -> CGFloat { title.count > 40 ? 30 : 34 }
}

/// One break: the Horizon landscape with the count, the line and the buttons, laid out at
/// 1280 × 800 and scaled to the display. Motions M09–M17 in docs/redesign/motion-spec.md.
struct BreakScreen: View {
    let session: BreakSession
    var closing = false
    var snooze: () -> Void = {}
    var skip: () -> Void = {}

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @State private var risen = false
    @State private var sunUp = false
    @State private var travel = 0.0
    @FocusState private var focus: Choice?

    private enum Choice { case snooze, skip }

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / HorizonScene.size.width, geo.size.height / HorizonScene.size.height)
            ZStack {
                scene
                content
                    .frame(width: HorizonScene.size.width, height: HorizonScene.size.height)
                    .scaleEffect(scale, anchor: .bottom)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
            }
        }
        .ignoresSafeArea()
        .onAppear(perform: enter)
        .onChange(of: closing) {
            guard closing, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.4).delay(0.1)) { risen = false }
        }
    }

    private var scene: some View {
        // Under Reduce Motion the sun steps once a second instead of gliding.
        TimelineView(.periodic(from: session.start, by: 1)) { tl in
            HorizonScene(progress: reduceMotion ? session.progress(at: tl.date) : travel,
                         dark: scheme == .dark, rtl: Font.isArabic, wash: true,
                         marks: session.long ? 5 : 0, done: session.finished,
                         rise: reduceMotion || risen ? 1 : 0,
                         sunScale: reduceMotion || sunUp ? 1 : 0)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.5), value: session.finished)
    }

    private func enter() {
        appeared = true
        guard !reduceMotion else { return }
        withAnimation(Motion.outExpo(0.9).delay(0.15)) { risen = true }
        withAnimation(Motion.outBack(0.4).delay(0.5)) { sunUp = true }
        travel = session.progress(at: .now)
        withAnimation(.linear(duration: session.remaining(at: .now))) { travel = 1 }
    }

    private var content: some View {
        ZStack(alignment: .top) {
            BlinkyView(mood: session.finished ? .happy : (session.long ? .stretching : .lookingAway), size: 210)
                .scaleEffect(x: Font.isArabic ? -1 : 1)
                .modifier(Arrival(shown: appeared, closing: closing, dy: 150, exitDy: 60,
                                  enter: Motion.outBack(0.65).delay(0.45), exit: .easeInOut(duration: 0.3)))
                .padding(.top, 568)
                .padding(.trailing, 115)
                .frame(maxWidth: .infinity, alignment: .trailing)

            VStack(spacing: 14) {
                count.modifier(arrival(dy: 10, delay: 0.6))
                Text(session.title)
                    .font(.blinky(OverlayView.titleSize(session.title), .bold))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 700)
                    .fixedSize(horizontal: false, vertical: true)
                    .id(session.title)
                    .transition(.opacity)
                    .modifier(arrival(dy: 10, delay: 0.7))
                Text(session.long ? Messages.stretchHint : Messages.breakHint)
                    .font(.blinky(Font.isArabic ? 17 : 16))
                    .foregroundStyle(Color.inkSoft)
                    .opacity(session.finished ? 0 : 1)
                    .accessibilityHidden(session.finished)
                    .modifier(arrival(dy: 8, delay: 0.8))
                buttons
                    .padding(.top, 30)
                    .modifier(arrival(dy: 8, delay: 0.9))
            }
            .padding(.top, 168)
            .animation(.easeInOut(duration: 0.3), value: session.title)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var count: some View {
        TimelineView(.periodic(from: session.start, by: 1)) { tl in
            let text = session.finished ? " " : OverlayView.clock(session.remaining(at: tl.date), long: session.long)
            Text(text)
                .font(.blinky(96, .bold).monospacedDigit())
                .foregroundStyle(Color.ink)
                .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: text)
                .frame(height: 96)
                .accessibilityLabel(session.finished ? Text(verbatim: "") : Text("\(Int(session.remaining(at: tl.date).rounded(.up))) seconds left"))
        }
    }

    private var buttons: some View {
        HStack(spacing: 12) {
            Button("Snooze 5 min", action: snooze)
                .buttonStyle(GlassButtonStyle(focused: focus == .snooze))
                .focused($focus, equals: .snooze)
            Button(action: skip) {
                HStack(spacing: 10) {
                    Text("Skip")
                    Text(verbatim: "esc")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.glassEdge))
                        .opacity(0.75)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(GlassButtonStyle(focused: focus == .skip, trailing: 16))
            .focused($focus, equals: .skip)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel("Skip")
            .accessibilityHint("Press Escape to skip")
        }
        .focusEffectDisabled()  // GlassButtonStyle draws its own ring
        .opacity(session.finished ? 0 : 1)
        .disabled(session.finished)
        .animation(.easeInOut(duration: 0.5), value: session.finished)
    }

    private func arrival(dy: CGFloat, delay: Double) -> Arrival {
        Arrival(shown: appeared, closing: closing, dy: dy, exitDy: 0,
                enter: Motion.outExpo(0.35).delay(delay), exit: .easeInOut(duration: 0.2))
    }
}

/// Fades and lifts a layer in, and out again when the overlay closes. Static under Reduce Motion.
private struct Arrival: ViewModifier {
    let shown: Bool, closing: Bool
    let dy: CGFloat, exitDy: CGFloat
    let enter: Animation, exit: Animation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let visible = reduceMotion || (shown && !closing)
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : (closing ? exitDy : dy))
            .animation(reduceMotion ? nil : (closing ? exit : enter), value: visible)
    }
}

private struct GlassButtonStyle: ButtonStyle {
    var focused: Bool
    var trailing: CGFloat = 24

    func makeBody(configuration: Configuration) -> some View {
        GlassLabel(configuration: configuration, focused: focused, trailing: trailing)
    }

    private struct GlassLabel: View {
        let configuration: Configuration
        let focused: Bool
        let trailing: CGFloat
        @State private var hovering = false
        @Environment(\.colorScheme) private var scheme
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let pressed = configuration.isPressed
            let lifted = hovering && !pressed && !reduceMotion
            configuration.label
                .font(.blinky(16, .bold))
                .foregroundStyle(Color.ink)
                .padding(.leading, 24)
                .padding(.trailing, trailing)
                .frame(minHeight: 48)
                .background(pressed ? Color.glassPressed : hovering ? Color.glassHover : Color.glass, in: Capsule(style: .circular))
                .overlay(Capsule(style: .circular).strokeBorder(Color.glassEdge))
                .background {
                    if focused {
                        Capsule(style: .circular).strokeBorder(Color.accentColor, lineWidth: 3).padding(-6)
                        Capsule(style: .circular).strokeBorder(scheme == .dark ? Color(hex: 0x1B2442) : .white, lineWidth: 3).padding(-3)
                    }
                }
                .contentShape(Capsule())
                .shadow(color: Color(hex: 0x141828, lifted ? 0.14 : 0), radius: 8, y: 6)
                .scaleEffect(pressed && !reduceMotion ? 0.96 : 1)
                .offset(y: lifted ? -1 : 0)
                .animation(Motion.outExpo(0.12), value: hovering)
                .animation(Motion.outExpo(0.08), value: pressed)
                .onHover { hovering = $0 }
        }
    }
}

// MARK: - Peek: a bubble grows out of the menu bar eye with one line (M06–M08).

enum PeekStyle: Equatable {
    case warning
    case question(breakDue: Bool)
    case reply(BlinkyView.Mood)
    case prayer(PrayerScene)  // the larger illustrated card

    var isPrayer: Bool {
        if case .prayer = self { true } else { false }
    }
    var isQuestion: Bool { hint != nil }
    var hint: String? {
        guard case .question(let breakDue) = self else { return nil }
        return breakDue ? Messages.breakReadyHint : Messages.stillThereHint
    }

    /// Blinky gets drowsier the more you snooze.
    static func replyMood(_ count: Int, serious: Bool) -> BlinkyView.Mood {
        if serious || count <= 1 { return .idle }
        return count < 5 ? .sleepy(0.62) : .asleep
    }
}

@Observable
final class PeekState {
    var visible = false
}

final class PeekController {
    private(set) var style: PeekStyle?
    private var panel: NSPanel?
    private var state: PeekState?
    private var hideWork: DispatchWorkItem?
    private var announceWork: DispatchWorkItem?

    func show(_ text: String, for seconds: Double = 3.5, style: PeekStyle = .reply(.idle)) {
        hide(animated: false)
        let rtlBar = NSApp.userInterfaceLayoutDirection == .rightToLeft  // which end of the menu bar the eye is at
        let state = PeekState()
        let host = NSHostingView(rootView: PeekView(text: text, style: style, state: state, growsFromLeft: rtlBar))
        let size = host.fittingSize
        let panel = PeekPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false  // drawn by the view, so it follows the growing bubble
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        panel.ignoresMouseEvents = !style.isPrayer  // a prayer card stays a while, so a click closes it
        panel.onClick = { [weak self] in self?.hide() }
        panel.contentView = host

        let screen = NSScreen.main ?? NSScreen.screens[0]
        // The NSStatusItem button lives in a window of this class; fall back to the top corner.
        let item = NSApp.windows.first { $0.className == "NSStatusBarWindow" && $0.screen == screen }?.frame
        let area = screen.visibleFrame, margin = PeekView.margin
        let edge = rtlBar ? (item.map { $0.minX - 10 } ?? area.minX + 8) : (item.map { $0.maxX + 10 } ?? area.maxX - 8)
        let bubbleWidth = size.width - 2 * margin
        let bubbleX = min(max(rtlBar ? edge : edge - bubbleWidth, area.minX + 8), area.maxX - bubbleWidth - 8)
        panel.setFrameOrigin(NSPoint(x: bubbleX - margin, y: area.maxY - 6 - size.height + PeekView.topMargin))
        panel.orderFrontRegardless()
        self.panel = panel
        self.style = style
        self.state = state

        let speak = DispatchWorkItem { announce([text, style.hint].compactMap { $0 }.joined(separator: " ")) }  // as the words land
        announceWork = speak
        var waits = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if style.isPrayer { waits = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + (waits ? 0.42 : 0), execute: speak)

        let work = DispatchWorkItem { [weak self] in self?.hide() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    func hide(animated: Bool = true) {
        hideWork?.cancel()
        announceWork?.cancel()
        guard let panel else { return }
        self.panel = nil
        style = nil
        guard animated else { return panel.orderOut(nil) }
        state?.visible = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { panel.orderOut(nil) }
    }
}

struct PeekView: View {
    let text: String
    let style: PeekStyle
    let state: PeekState
    var growsFromLeft = false

    static let margin: CGFloat = 30, topMargin: CGFloat = 10  // room for the shadow

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    private var mood: BlinkyView.Mood {
        if case .reply(let mood) = style { return mood }
        return Prefs.serious ? .idle : .alert
    }

    var body: some View {
        let visible = state.visible
        let shape = Pill(progress: visible || reduceMotion ? 1 : 0, fromLeft: growsFromLeft)
        let dark = scheme == .dark
        content
            .blinkyLanguage()
            .background(shape.fill(dark ? Color(hex: 0x2C303E, 0.97) : .white.opacity(0.97))
                .shadow(color: Color(hex: 0x141828, 0.2), radius: 15, y: 10))
            .clipShape(shape)
            .overlay(shape.stroke(dark ? Color.white.opacity(0.1) : Color(hex: 0x29243A, 0.08)))
            .animation(reduceMotion ? nil : visible ? Motion.peekWidth.delay(0.12) : Motion.outExpo(0.2).delay(0.1), value: visible)
            .scaleEffect(visible || reduceMotion ? 1 : 0.6, anchor: growsFromLeft ? .topLeading : .topTrailing)
            .offset(y: visible || reduceMotion ? 0 : -8)
            .opacity(visible ? 1 : 0)
            .animation(reduceMotion ? .easeInOut(duration: visible ? 0.2 : 0.3)
                       : visible ? Motion.outExpo(0.12) : Motion.outExpo(0.15).delay(0.25), value: visible)
            .padding(.horizontal, Self.margin)
            .padding(.top, Self.topMargin)
            .padding(.bottom, 36)
            .environment(\.layoutDirection, .leftToRight)  // growth follows the menu bar, not the language
            .onAppear {
                start = Date()
                state.visible = true
            }
    }

    @ViewBuilder private var content: some View {
        if case .prayer(let scene) = style { card(scene) } else { bubble }
    }

    /// The words sit on the bubble, never on the sky, so their contrast is the same in every scene.
    private func card(_ scene: PrayerScene) -> some View {
        let visible = state.visible
        return VStack(spacing: 0) {
            PrayerSceneView(scene: scene)
            Text(text)
                .font(.blinky(14, .semibold))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(width: PrayerSceneView.size.width, alignment: .leading)
                .frame(minHeight: 44)
                .offset(y: visible || reduceMotion ? 0 : 4)
                .opacity(visible || reduceMotion ? 1 : 0)
                .animation(reduceMotion ? nil : visible ? Motion.outExpo(0.18).delay(0.42) : Motion.outExpo(0.15), value: visible)
        }
        .frame(width: PrayerSceneView.size.width)
        .fixedSize()
    }

    private var bubble: some View {
        let visible = state.visible
        return VStack(spacing: 0) {
            if style.isQuestion, let url = Bundle.main.url(forResource: "still-there", withExtension: "mp4") {
                LoopingVideo(url: url)
                    .frame(width: 352, height: 198)
                    .accessibilityHidden(true)
            }
            HStack(spacing: 10) {
                if !style.isQuestion {
                    BlinkyView(mood: mood, size: 48)
                        .scaleEffect(x: Font.isArabic ? -1 : 1)
                        .offset(y: visible || reduceMotion ? 0 : 34)
                        .animation(reduceMotion ? nil : Motion.pop.delay(0.3), value: visible)
                        .frame(width: 48, height: 44)
                        .clipped()
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(text)
                        .font(.blinky(14, .semibold))
                        .foregroundStyle(Color.ink)
                    if style == .warning { dots }
                    if let hint = style.hint {
                        Text(hint)
                            .font(.blinky(12))
                            .foregroundStyle(Color.inkSoft)
                    }
                }
                .offset(y: visible || reduceMotion ? 0 : 4)
                .opacity(visible || reduceMotion ? 1 : 0)
                .animation(reduceMotion ? nil : visible ? Motion.outExpo(0.18).delay(0.42) : Motion.outExpo(0.15), value: visible)
            }
            .padding(.leading, style.isQuestion ? 16 : 8)
            .padding(.trailing, 16)
            .padding(.vertical, style.isQuestion ? 12 : 8)
            .frame(width: style.isQuestion ? 352 : nil, alignment: .leading)  // as wide as the video
            if style == .warning { strip }
        }
        .fixedSize()
    }

    /// One dot per second left before the break.
    private var dots: some View {
        TimelineView(.periodic(from: start, by: 1)) { tl in
            let gone = Int(tl.date.timeIntervalSince(start).rounded())
            HStack(spacing: 4) {
                ForEach(0..<10, id: \.self) { i in
                    Circle()
                        .fill(i >= gone ? Color.accentColor : scheme == .dark ? .white.opacity(0.18) : Color(hex: 0xDCE2EE))
                        .frame(width: 6, height: 6)
                }
            }
            .animation(reduceMotion ? nil : .linear(duration: 0.12), value: gone)
        }
        .accessibilityHidden(true)
    }

    private var strip: some View {
        let dark = scheme == .dark
        return LinearGradient(colors: [Color(hex: dark ? 0x1B2442 : 0x9ED1FF), Color(hex: dark ? 0x3A4675 : 0xE3F3FF)],
                              startPoint: .top, endPoint: .bottom)
            .frame(height: 18)
            .overlay(alignment: .top) {
                GeometryReader { geo in
                    Ellipse().fill(Color(hex: dark ? 0x2E5D4B : 0x8FD19E))
                        .frame(width: geo.size.width * 1.4, height: 30)
                        .offset(x: -geo.size.width * 0.2, y: 8)
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// The bubble outline, growing from a 30 pt pebble in the top corner nearest the icon.
private nonisolated struct Pill: Shape {
    var progress: Double
    var fromLeft: Bool
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let w = 30 + (rect.width - 30) * progress
        let h = 30 + (rect.height - 30) * min(progress, 1)
        let frame = CGRect(x: fromLeft ? rect.minX : rect.maxX - w, y: rect.minY, width: w, height: h)
        return Path(roundedRect: frame, cornerRadius: 18 - 3 * (1 - min(progress, 1)), style: .circular)
    }
}

// MARK: - Regular windows for Settings and Onboarding.

final class WindowPresenter {
    private var windows: [String: NSWindow] = [:]

    func show<V: View>(_ id: String, title: String, @ViewBuilder content: () -> V) {
        let window = windows[id] ?? {
            let w = NSWindow(contentViewController: NSHostingController(rootView: content()))
            w.title = title
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            windows[id] = w
            // Forget closed windows so their views (and the onboarding video) are torn down.
            _ = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { _ = self?.windows.removeValue(forKey: id) }
            }
            return w
        }()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()  // activation is only a request on macOS 14+; still show up on top
    }

    func close(_ id: String) {
        windows.removeValue(forKey: id)?.close()
    }
}
