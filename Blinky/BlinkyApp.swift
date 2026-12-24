import AppKit
import SwiftUI
import os

@main
struct BlinkyApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    // Everything lives in the status item; SwiftUI just needs a scene.
    var body: some Scene { Settings { EmptyView() } }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBar: StatusMenu?
    func applicationDidFinishLaunching(_ notification: Notification) {
        Font.registerBundledFonts()
        menuBar = StatusMenu(model: AppModel())
    }
}

/// The menu bar item. Plain NSStatusItem + NSMenu: SwiftUI's MenuBarExtra didn't open on click on macOS 27.
final class StatusMenu: NSObject, NSMenuDelegate {
    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let log = Logger(subsystem: "app.blinky.Blinky", category: "menu")

    init(model: AppModel) {
        self.model = model
        super.init()
        item.button?.imagePosition = .imageLeading
        item.button?.setAccessibilityLabel("Blinky")
        let menu = NSMenu()
        menu.delegate = self
        // The app's language can differ from the Mac's, and menus only follow the Mac's.
        menu.userInterfaceLayoutDirection = Font.isArabic ? .rightToLeft : .leftToRight
        if Font.isArabic { menu.font = NSFont(name: Font.thmanyah(.regular), size: NSFont.menuFont(ofSize: 0).pointSize) }
        item.menu = menu
        refreshButton()
        #if DEBUG
        if UserDefaults.standard.string(forKey: "demo") == "menu" {  // for tools/screenshots.sh
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.item.button?.performClick(nil) }
        }
        #endif
    }

    /// Redraws the icon and "12m" whenever the model changes them.
    private func refreshButton() {
        withObservationTracking {
            item.button?.image = model.menuIcon
            item.button?.title = model.menuBarText.isEmpty ? "" : " " + model.menuBarText
        } onChange: { [weak self] in
            DispatchQueue.main.async { self?.refreshButton() }
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        log.notice("menu opened")
        if model.clock.isIdle { model.tick() }  // opening the menu is coming back, so don't say we're waiting for you
        menu.removeAllItems()
        menu.addItem(header())
        menu.addItem(.separator())
        menu.addItem(action(String(localized: "Start break now")) { $0.startBreak() })
        if model.isPaused {
            menu.addItem(action(String(localized: "Resume")) { $0.resume() })
        } else {
            let pause = NSMenuItem(title: String(localized: "Pause"), action: nil, keyEquivalent: "")
            pause.submenu = NSMenu()
            pause.submenu?.font = menu.font
            pause.submenu?.userInterfaceLayoutDirection = menu.userInterfaceLayoutDirection
            pause.submenu?.addItem(action(String(localized: "For 30 minutes")) { $0.pause(for: 30 * 60) })
            pause.submenu?.addItem(action(String(localized: "For 1 hour")) { $0.pause(for: 60 * 60) })
            pause.submenu?.addItem(action(String(localized: "Until resumed")) { $0.pause(for: nil) })
            menu.addItem(pause)
        }
        addPrayers(to: menu)
        menu.addItem(.separator())
        menu.addItem(action(String(localized: "Settings…"), key: ",") { $0.showSettings() })
        menu.addItem(action(String(localized: "Quit Blinky"), key: "q") { _ in NSApp.terminate(nil) })
    }

    private func addPrayers(to menu: NSMenu) {
        guard Prefs.prayers else { return }
        let prayers = model.prayers, now = Date()
        menu.addItem(.separator())
        if prayers.settings == nil {
            menu.addItem(action(String(localized: "Set your location for prayer times…")) { $0.showSettings() })
            return
        }
        if prayers.timeZoneMoved {
            menu.addItem(action(String(localized: "Time zone changed. Update prayer location…")) { $0.showSettings() })
        }
        let next = prayers.clock.next(at: now)
        let line = next.map { Messages.Prayers.next($0, at: now) }
        menu.addItem(info(line ?? String(localized: "Can't calculate prayer times here")))
        if let current = prayers.clock.current(at: now) {
            let name = Messages.Prayers.name(current)
            let prayed = prayers.clock.isPrayed(current)
            menu.addItem(action(prayed ? String(localized: "Undo: \(name) prayed") : String(localized: "I prayed \(name)")) {
                prayed ? $0.prayers.setPrayed(false, for: current) : $0.answerPrayer(true, for: current)
            })
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        model.settleIcon()
    }

    func menuDidClose(_ menu: NSMenu) {
        menu.items.first?.view = nil  // stops the header's blink while the menu is closed
    }

    private func header() -> NSMenuItem {
        let mood: BlinkyView.Mood = model.isPaused ? .asleep
            : model.clock.isIdle || model.clock.progress > 2.0 / 3 ? .sleepy(0.62) : .idle
        return hosted(MenuHeaderView(
            status: model.statusLine, streak: model.streakLine, progress: model.clock.progress,
            paused: model.isPaused, mood: mood),
            label: [model.statusLine, model.streakLine].compactMap { $0 }.joined(separator: ", "))
    }

    /// A line to read, not click. A disabled item would be dimmed until it's unreadable on the menu's glass.
    private func info(_ text: String) -> NSMenuItem {
        hosted(Text(text)
            .font(.blinky(NSFont.menuFont(ofSize: 0).pointSize, design: .default))
            .foregroundStyle(.primary.opacity(0.8))
            .fixedSize()
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
            .accessibilityHidden(true), label: text)
    }

    private func hosted(_ content: some View, label: String) -> NSMenuItem {
        let view = NSHostingView(rootView: content.blinkyLanguage())
        view.frame.size = view.fittingSize
        view.autoresizingMask = .width
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.staticText)
        view.setAccessibilityLabel(label)
        let i = NSMenuItem()
        i.view = view
        i.isEnabled = false
        return i
    }

    private func action(_ title: String, key: String = "", _ run: @escaping (AppModel) -> Void) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: #selector(MenuAction.fire), keyEquivalent: key)
        let target = MenuAction { [model] in run(model) }
        i.target = target
        i.representedObject = target  // menu items hold targets weakly; this keeps it alive
        return i
    }
}

/// The picture at the top of the menu, with the two lines the menu used to list.
struct MenuHeaderView: View {
    let status: String
    let streak: String?
    let progress: Double
    let paused: Bool
    let mood: BlinkyView.Mood
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HorizonScene(progress: progress, dark: paused || scheme == .dark, rtl: Font.isArabic, still: true, arcDrop: 280)
                .frame(height: 92)
                .overlay(alignment: .bottomTrailing) {
                    BlinkyView(mood: mood, size: 74, drifting: false)
                        .scaleEffect(x: Font.isArabic ? -1 : 1)
                        .offset(y: 4)
                        .padding(.trailing, 4)
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .padding(.bottom, 4)
            Text(status)
                .font(.blinky(13, .bold))
                .padding(.horizontal, 8)
            if let streak {
                Text(streak)
                    .font(.blinky(12))
                    .foregroundStyle(.primary.opacity(0.8))  // .secondary fades out on the menu's glass
                    .padding(.horizontal, 8)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 2)
        .padding(.bottom, 4)
        .frame(minWidth: 280, maxWidth: .infinity, alignment: .leading)  // a long item can widen the menu
        .accessibilityHidden(true)  // the hosting view speaks for it
    }
}

private final class MenuAction: NSObject {
    let run: () -> Void
    init(_ run: @escaping () -> Void) { self.run = run }
    @objc func fire() { run() }
}
