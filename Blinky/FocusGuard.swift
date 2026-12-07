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
