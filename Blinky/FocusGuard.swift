import AppKit
import IOKit.pwr_mgt

/// Decides whether a break would interrupt a full-screen video, a presentation, or a call.
/// Videos, slideshows and calls all keep the display awake, so that's the signal we start from.
enum FocusGuard {
    // shortcut: browser-based calls (Meet etc.) are only caught when full screen; extend this list if needed.
    static let callApps: Set<String> = [
        "us.zoom.xos", "com.microsoft.teams2", "com.microsoft.teams", "com.apple.FaceTime",
        "com.cisco.webexmeetingsapp", "Cisco-Systems.Spark", "com.tinyspeck.slackmacgap",
    ]

    static func shouldDefer() -> Bool {
        let blockers = displaySleepBlockers()
        guard !blockers.isEmpty else { return false }
        let inCall = blockers.contains { pid in
            NSRunningApplication(processIdentifier: pid)?.bundleIdentifier.map(callApps.contains) ?? false
        }
        return inCall || frontmostIsFullScreen()
    }

    static func displaySleepBlockers() -> [pid_t] {
        var out: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&out) == kIOReturnSuccess,
              let byPID = out?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return [] }
        let me = ProcessInfo.processInfo.processIdentifier
        let types: Set<String> = ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"]
        return byPID.compactMap { pid, assertions in
            let blocks = assertions.contains { types.contains($0["AssertType"] as? String ?? "") }
            return blocks && pid.int32Value != me ? pid.int32Value : nil
        }
    }

    static func frontmostIsFullScreen() -> Bool {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        let screenSizes = NSScreen.screens.map(\.frame.size)
        return windows.contains { w in
            guard (w[kCGWindowOwnerPID as String] as? pid_t) == pid,
                  (w[kCGWindowLayer as String] as? Int) == 0,
                  let dict = w[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dict) else { return false }
            return screenSizes.contains(bounds.size)
        }
    }
}

/// When you last touched the Mac yourself. The system's idle time can't say: a mouse jiggler resets it,
/// even the hardware-only one. Its events carry its process ID, though, and real ones carry 0.
final class InputWatch {
    private var lastTouch = Date()

    init() {
        let mouse: NSEvent.EventTypeMask = [
            .mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseDragged, .rightMouseDragged,
            .otherMouseDragged, .scrollWheel, .gesture, .magnify, .swipe,
        ]
        let see = { [weak self] (event: NSEvent) in
            if let e = event.cgEvent, Self.isReal(e) { self?.lastTouch = Date() }
        }
        // Mouse events need no permission. The app watches for its whole life, so the monitors are never removed.
        _ = NSEvent.addGlobalMonitorForEvents(matching: mouse, handler: see)
        _ = NSEvent.addLocalMonitorForEvents(matching: mouse) { see($0); return $0 }  // Blinky's own windows
    }

    // shortcut: fake key presses still count, since seeing who sent a key needs the Input Monitoring permission.
    var idleSeconds: TimeInterval { min(max(0, Date().timeIntervalSince(lastTouch)), AppModel.secondsSinceTyping()) }

    static func isReal(_ event: CGEvent) -> Bool { event.getIntegerValueField(.eventSourceUnixProcessID) == 0 }
}
