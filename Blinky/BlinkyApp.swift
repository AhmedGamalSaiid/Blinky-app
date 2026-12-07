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
        if Font.isArabic { menu.font = NSFont(name: Font.thmanyah(.regular), size: NSFont.menuFont(ofSize: 0).pointSize) }
        item.menu = menu
        refreshButton()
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
        menu.removeAllItems()
        menu.addItem(disabled(model.statusLine))
        if let streak = model.streakLine { menu.addItem(disabled(streak)) }
        menu.addItem(.separator())
        menu.addItem(action(String(localized: "Start break now")) { $0.startBreak() })
        if model.isPaused {
            menu.addItem(action(String(localized: "Resume")) { $0.resume() })
        } else {
            let pause = NSMenuItem(title: String(localized: "Pause"), action: nil, keyEquivalent: "")
            pause.submenu = NSMenu()
            pause.submenu?.font = menu.font
            pause.submenu?.addItem(action(String(localized: "For 30 minutes")) { $0.pause(for: 30 * 60) })
            pause.submenu?.addItem(action(String(localized: "For 1 hour")) { $0.pause(for: 60 * 60) })
            pause.submenu?.addItem(action(String(localized: "Until resumed")) { $0.pause(for: nil) })
            menu.addItem(pause)
        }
        menu.addItem(.separator())
        menu.addItem(action(String(localized: "Settings…"), key: ",") { $0.showSettings() })
        menu.addItem(action(String(localized: "Quit Blinky"), key: "q") { _ in NSApp.terminate(nil) })
    }

    private func disabled(_ title: String) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: nil, keyEquivalent: "")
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

private final class MenuAction: NSObject {
    let run: () -> Void
    init(_ run: @escaping () -> Void) { self.run = run }
    @objc func fire() { run() }
}
