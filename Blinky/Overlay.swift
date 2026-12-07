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

/// Borderless panels can't take keyboard focus unless they say so.
final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

struct OverlayView: View {
    let model: AppModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black.opacity(scheme == .dark ? 0.35 : 0.12).ignoresSafeArea()
            if let s = model.session {
                VStack(spacing: 0) {
                    ZStack {
                        TimelineView(.animation(minimumInterval: reduceMotion ? 1 : 1.0 / 30)) { tl in
                            CountdownRing(progress: s.progress(at: tl.date), lineWidth: 12)
                        }
                        BlinkyView(mood: s.finished ? .happy : (s.long ? .stretching : .lookingAway), size: 190)
                    }
                    .frame(width: 290, height: 290)
                    .scaleEffect(appeared || reduceMotion ? 1 : 0.92)

                    TimelineView(.periodic(from: s.start, by: 1)) { tl in
                        Text(s.finished ? " " : Self.clock(s.remaining(at: tl.date), long: s.long))
                            .font(.blinky(44, .semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText(countsDown: true))
                            .accessibilityLabel(s.finished ? Text(verbatim: "") : Text("\(Int(s.remaining(at: tl.date).rounded(.up))) seconds left"))
                    }
                    .padding(.top, 20)

                    Text(s.title)
                        .font(.blinky(30, .semibold))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 640)
                        .fixedSize(horizontal: false, vertical: true)
                        .id(s.title)
                        .transition(.opacity)
                        .padding(.top, 20)

                    VStack(spacing: 0) {
                        Text(s.long ? Messages.stretchHint : Messages.breakHint)
                            .font(.blinky(15))
                            .foregroundStyle(.secondary)
                            .padding(.top, 10)

                        HStack(spacing: 12) {
                            Button("Snooze 5 min", action: model.snooze)
                            Button("Skip", action: model.skip)
                                .keyboardShortcut(.cancelAction)
                                .accessibilityHint("Press Escape to skip")
                        }
                        .controlSize(.extraLarge)
                        .font(.blinky(15))
                        .padding(.top, 44)

                        Text("Press Esc to skip")
                            .font(.blinky(10, design: .default))
                            .foregroundStyle(.tertiary)
                            .padding(.top, 10)
                            .accessibilityHidden(true)
                    }
                    .opacity(s.finished ? 0 : 1)
                    .disabled(s.finished)
                }
                .animation(.easeInOut(duration: 0.5), value: s.finished)
            }
        }
        .onAppear {
            withAnimation(.spring(duration: 0.8, bounce: 0.3)) { appeared = true }
        }
    }

    static func clock(_ remaining: TimeInterval, long: Bool) -> String {
        let s = Int(remaining.rounded(.up))
        return long ? String(format: "%d:%02d", s / 60, s % 60) : "\(s)"
    }
}

struct CountdownRing: View {
    var progress: Double
    var lineWidth: CGFloat = 10

    var body: some View {
        ZStack {
            Circle().stroke(.primary.opacity(0.1), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .accessibilityHidden(true)
    }
}

// MARK: - Peek: Blinky pops out under the menu bar with one line.

final class PeekController {
    private var panel: NSPanel?
    private var hideWork: DispatchWorkItem?

    func show(_ text: String, for seconds: Double = 3.5) {
        hide(animated: false)
        let host = NSHostingView(rootView: PeekView(text: text).blinkyLanguage())
        let size = host.fittingSize
        let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.contentView = host

        let screen = NSScreen.main ?? NSScreen.screens[0]
        // The NSStatusItem button lives in a window of this class; fall back to the top-right corner.
        let item = NSApp.windows.first { $0.className == "NSStatusBarWindow" && $0.screen == screen }?.frame
        let anchorX = item?.minX ?? screen.visibleFrame.maxX - size.width
        let x = min(max(anchorX - 10, screen.visibleFrame.minX + 8), screen.visibleFrame.maxX - size.width - 8)
        let y = screen.visibleFrame.maxY - size.height - 6
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panel.setFrameOrigin(NSPoint(x: x, y: y + (reduceMotion ? 0 : 10)))
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.35
            panel.animator().alphaValue = 1
            panel.animator().setFrameOrigin(NSPoint(x: x, y: y))
        }
        self.panel = panel
        announce(text)

        let work = DispatchWorkItem { [weak self] in self?.hide() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    func hide(animated: Bool = true) {
        hideWork?.cancel()
        guard let panel else { return }
        self.panel = nil
        guard animated else { return panel.orderOut(nil) }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.4
            panel.animator().alphaValue = 0
        }, completionHandler: {
            MainActor.assumeIsolated { panel.orderOut(nil) }
        })
    }
}

struct PeekView: View {
    let text: String
    @State private var peeked = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 10) {
            BlinkyView(mood: .idle, size: 40)
                .offset(y: peeked || reduceMotion ? 4 : -40)
                .frame(width: 40, height: 36)
                .clipped()
            Text(text)
                .font(.blinky(12, .medium))
                .fixedSize()
        }
        .padding(.leading, 10)
        .padding(.trailing, 16)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.primary.opacity(0.08)))
        .padding(1)
        .onAppear {
            withAnimation(.spring(duration: 0.6, bounce: 0.45).delay(0.15)) { peeked = true }
        }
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
