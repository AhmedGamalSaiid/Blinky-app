import AppKit
import Observation
import UserNotifications

/// Settings live in UserDefaults; views bind to the same keys with @AppStorage.
enum Prefs {
    static let defaults: [String: Any] = [
        "workInterval": 1200.0, "breakLength": 20.0, "sound": true, "warning": true,
        "longBreaks": true, "streaks": true, "serious": false, "onboarded": false,
    ]
    private static var d: UserDefaults { .standard }
    static var workInterval: TimeInterval { max(5, d.double(forKey: "workInterval")) }
    static var breakLength: TimeInterval { max(5, d.double(forKey: "breakLength")) }
    static var sound: Bool { d.bool(forKey: "sound") }
    static var warning: Bool { d.bool(forKey: "warning") }
    static var longBreaks: Bool { d.bool(forKey: "longBreaks") }
    static var streaks: Bool { d.bool(forKey: "streaks") }
    static var serious: Bool { d.bool(forKey: "serious") }
}

/// Picks what Blinky says, honoring Serious mode.
enum Say {
    private static var last = ""

    static func pick(_ list: [String]) -> String {
        var line = list.randomElement() ?? ""
        while list.count > 1 && line == last { line = list.randomElement() ?? "" }
        last = line
        return line
    }

    static func breakTitle(long: Bool) -> String {
        if Prefs.serious { return long ? Messages.Serious.stretchTitle : Messages.Serious.breakTitle }
        return pick(long ? Messages.stretches : Messages.breaks)
    }
    static func snooze(_ count: Int) -> String {
        Prefs.serious ? Messages.Serious.snooze : Messages.snoozes[min(max(count, 1), Messages.snoozes.count) - 1]
    }
    static func done() -> String { Prefs.serious ? Messages.Serious.done : pick(Messages.done) }
    static var warning: String { Prefs.serious ? Messages.Serious.warning : Messages.warning }
    static var deferred: String { Prefs.serious ? Messages.Serious.deferred : Messages.deferred }
}

struct BreakSession {
    let id = UUID()
    let long: Bool
    let length: TimeInterval
    let start = Date()
    var title: String
    var finished = false

    var end: Date { start + length }
    func remaining(at date: Date) -> TimeInterval { max(0, end.timeIntervalSince(date)) }
    func progress(at date: Date) -> Double { finished ? 1 : min(1, max(0, date.timeIntervalSince(start) / length)) }
}

func announce(_ text: String) {
    NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                         userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
}

@Observable
final class AppModel {
    private(set) var clock: BreakClock
    private(set) var pausedUntil: Date?
    private(set) var session: BreakSession?
    private(set) var overlayClosing = false  // starts the overlay's exit choreography
    // Stored, not computed from `clock`, so the menu bar only redraws when they actually change.
    private(set) var menuIcon = MenuBarIcon.image(lid: MenuBarIcon.awake)
    private(set) var menuBarText = ""
    private(set) var streakLine: String?

    @ObservationIgnored private var iconLid = MenuBarIcon.awake
    @ObservationIgnored private var iconGlance = false
    @ObservationIgnored private var lidSpring: Task<Void, Never>?
    @ObservationIgnored private var snoozeCount = 0
    @ObservationIgnored private var absence = Absence()
    @ObservationIgnored private var lastTick = Date()
    @ObservationIgnored private lazy var input = InputWatch()  // lazy, so tests don't watch the mouse
    @ObservationIgnored private let overlay = OverlayController()
    @ObservationIgnored private let peek = PeekController()
    @ObservationIgnored private let windows = WindowPresenter()
    @ObservationIgnored let prayers = PrayerReminders()

    init() {
        UserDefaults.standard.register(defaults: Prefs.defaults)
        clock = BreakClock(interval: Prefs.workInterval)
        refreshMenuText()
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        startTimer()
        observeSystem()
        prayers.onRemind = { [weak self] in self?.peek.show($0, for: 30, style: .prayer($1)) }
        prayers.onAnswer = { [weak self] in self?.answerPrayer($0, for: $1) }
        prayers.onAsk = { [weak self] in self?.showPrayerQuestion($0) }
        prayers.onSettled = { [weak self] in
            self?.windows.close("prayer-" + $0)
            if self?.peek.style?.isPrayer == true { self?.peek.hide() }
        }
        prayers.start()
        if !UserDefaults.standard.bool(forKey: "onboarded") {
            DispatchQueue.main.async { self.showOnboarding() }
        }
        #if DEBUG
        // Screenshot hook for tools/screenshots.sh: `open Blinky.app --args -demo break`
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            switch UserDefaults.standard.string(forKey: "demo") {
            case "settings": self.showSettings()
            case "break": self.startBreak()
            case "stretch": self.startBreak(long: true)
            case "warning": self.peek.show(Say.warning, for: 30, style: .warning)
            case "question": self.askStillThere()
            case "snooze": self.peek.show(Say.snooze(2), for: 30, style: .reply(PeekStyle.replyMood(2, serious: Prefs.serious)))
            case "prayer", "prayerQuestion": self.demoPrayer()
            default: break
            }
        }
        #endif
    }

    #if DEBUG
    /// `-demo prayer -demoScene checkIn -demoPrayer isha -demoDay 2026-12-13`
    private func demoPrayer() {
        let d = UserDefaults.standard
        let day = (d.string(forKey: "demoDay") ?? "2026-12-13").split(separator: "-").compactMap { Int($0) }
        let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: day[0], month: day[1], day: day[2], hour: 14, minute: 38))!
        let window = PrayerWindow(prayer: Prayer(rawValue: d.string(forKey: "demoPrayer") ?? "") ?? .dhuhr,
                                  day: DateComponents(year: day[0], month: day[1], day: day[2]),
                                  isFriday: Calendar(identifier: .gregorian).component(.weekday, from: date) == 6, start: date - 7200, end: date)
        if d.string(forKey: "demo") == "prayerQuestion" { return showPrayerQuestion(window) }
        let kind = PrayerScene.Kind(rawValue: d.string(forKey: "demoScene") ?? "") ?? .adhan
        let text = switch kind {
        case .adhan: Messages.Prayers.hint(.adhan, window, at: date)
        case .checkIn: Messages.Prayers.question(window)
        case .lastCall: Messages.Prayers.ends(window)
        case .prayed: Messages.Prayers.settled(window)
        case .notYet: Messages.Prayers.later(window)
        }
        peek.show(text, for: max(d.double(forKey: "demoSeconds"), 5), style: .prayer(PrayerScene(kind, window)))
    }
    #endif

    // MARK: Menu text

    var isPaused: Bool { pausedUntil != nil }

    var statusLine: String {
        if let pausedUntil {
            return pausedUntil == .distantFuture ? String(localized: "Paused") : String(localized: "Paused until \(pausedUntil.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: .blinky)))")
        }
        if clock.isIdle { return String(localized: "Waiting for you to come back") }
        return String(localized: "Next break in \(OverlayView.clock(clock.remaining, long: true))")
    }

    // MARK: Actions

    func startBreak(long: Bool = false) {
        guard session == nil else { return }
        clearPeek()
        let title = Say.breakTitle(long: long)
        let session = BreakSession(long: long, length: long ? 300 : Prefs.breakLength, title: title)
        self.session = session
        overlayClosing = false
        updateIcon()  // drops the glance
        DispatchQueue.main.asyncAfter(deadline: .now() + session.length) {
            // Not after Snooze/Skip/sleep: the session lingers through the fade-out.
            if self.session?.id == session.id && self.session?.finished == false && self.overlay.isShowing { self.finishBreak() }
        }
        play("ChimeStart")
        overlay.show(model: self)
        announce(title)
    }

    func snooze() {
        guard let session, !session.finished, overlay.isShowing else { return }  // ignore clicks during the fade-out
        snoozeCount += 1
        clock.startCycle(length: 300)
        let reply = Say.snooze(snoozeCount)
        let mood = PeekStyle.replyMood(snoozeCount, serious: Prefs.serious)
        closeOverlay { self.peek.show(reply, style: .reply(mood)) }
    }

    func skip() {
        guard let session, overlay.isShowing else { return }
        if !session.finished { clock.finishBreak(long: session.long) }
        closeOverlay()
    }

    func pause(for seconds: TimeInterval?) {
        pausedUntil = seconds.map { Date() + $0 } ?? .distantFuture
        if peek.style?.isPrayer != true { peek.hide() }  // Pause is for breaks only
        updateIcon()
    }

    func resume() {
        pausedUntil = nil
        clock.restartFresh()
        updateIcon()
    }

    func showSettings() {
        windows.show("settings", title: String(localized: "Blinky Settings")) { [prayers] in SettingsView(prayers: prayers) }
    }

    /// macOS can hide a notification's buttons, so clicking it asks again here.
    private func showPrayerQuestion(_ window: PrayerWindow) {
        let id = "prayer-" + window.key
        windows.show(id, title: Messages.Prayers.name(window)) { [windows] in
            PrayerQuestionView(window: window) { [weak self] prayed in
                windows.close(id)
                self?.answerPrayer(prayed, for: window)
            }
        }
    }

    /// Records the answer, then a small moment for it, unless something else has the screen.
    func answerPrayer(_ prayed: Bool, for window: PrayerWindow) {
        if prayed { prayers.setPrayed(true, for: window) } else { prayers.notYet() }
        guard session == nil, absence.reasons.isEmpty, !FocusGuard.shouldDefer() else { return }
        peek.show(prayed ? Messages.Prayers.settled(window) : Messages.Prayers.later(window),
                  style: .prayer(PrayerScene(prayed ? .prayed : .notYet, window)))
    }

    func showOnboarding() {
        windows.show("onboarding", title: String(localized: "Welcome to Blinky")) {
            OnboardingView { [weak self] in self?.finishOnboarding() }
        }
    }

    private func finishOnboarding() {
        UserDefaults.standard.set(true, forKey: "onboarded")
        windows.close("onboarding")
        clock.restartFresh()
    }

    // MARK: Loop

    private func startTimer() {
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = 0.5  // lets macOS batch wake-ups; BreakClock uses real elapsed time anyway
        RunLoop.main.add(t, forMode: .common)  // keeps ticking while the menu is open
    }

    func tick() {
        let now = Date()
        let dt = min(now.timeIntervalSince(lastTick), 60)  // bigger gaps mean sleep, handled by notifications
        lastTick = now

        let idle = input.idleSeconds
        // In case macOS never said an absence ended. The few seconds skip the input that started it.
        if !absence.reasons.isEmpty, now.timeIntervalSince(absence.since) > 5, idle < 2, Self.sessionIsVisible {
            cameBack(Set(Absence.Reason.allCases))
        }

        // Before the early returns: Pause is for breaks only, and a held reminder catches up after the break.
        prayers.tick(busy: session != nil || !absence.reasons.isDisjoint(with: [.asleep, .locked]),
                     idle: idle, awayAfter: clock.restLimit)
        if session != nil { return }
        if let pausedUntil {
            if now >= pausedUntil { resume() }
            return
        }
        guard absence.reasons.isEmpty else { return }

        if clock.interval != Prefs.workInterval { clock.interval = Prefs.workInterval }
        switch clock.advance(by: dt, idle: idle, sinceTyping: Self.secondsSinceTyping(),
                             focused: FocusGuard.shouldDefer, longBreaks: Prefs.longBreaks) {
        case .warning?:
            if Prefs.warning && peek.style?.isPrayer != true && !FocusGuard.shouldDefer() { peek.show(Say.warning, for: 5, style: .warning) }
        case .breakDue(let long)?:
            if FocusGuard.shouldDefer() {
                notifyDeferred()
                clock.startCycle()
            } else {
                startBreak(long: long)
            }
        case .stillThere?:
            if peek.style?.isPrayer != true && !FocusGuard.shouldDefer() { askStillThere() }
        case .cameBack?:
            if peek.style?.isQuestion == true { peek.hide() }  // a prayer reminder may have taken its place
        case nil:
            break
        }
        updateIcon()
    }

    /// Any key or mouse move is a yes; the bubble leaves by itself after 30 seconds.
    private func askStillThere() {
        peek.show(Messages.stillThere, for: clock.idleLimit - clock.askAfter, style: .question(breakDue: clock.remaining <= 0))
    }

    private func finishBreak() {
        guard var s = session else { return }
        s.finished = true
        s.title = Say.done()
        session = s
        play("ChimeEnd")
        announce(s.title)
        snoozeCount = 0
        clock.finishBreak(long: s.long)
        if Prefs.streaks {
            var streak = Streak.load()
            streak.record(Date())
            streak.save()
        }
        refreshMenuText()
        let id = s.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if self.session?.id == id && self.overlay.isShowing { self.closeOverlay() }
        }
    }

    private func closeOverlay(then done: (@MainActor () -> Void)? = nil) {
        overlayClosing = true
        overlay.hide {
            self.session = nil
            self.updateIcon()
            self.springLidOpen()
            done?()
        }
    }

    private func updateIcon() {
        refreshMenuText()
        let lid = MenuBarIcon.lid(progress: clock.progress, paused: isPaused)
        let glance = !isPaused && !clock.isIdle && session == nil && clock.remaining <= clock.warningLead
        guard lid != iconLid || glance != iconGlance else { return }
        lidSpring?.cancel()
        iconLid = lid
        iconGlance = glance
        menuIcon = MenuBarIcon.image(lid: lid, glance: glance)
    }

    /// M03: after a break the lid opens through four frames, with a little overshoot.
    private func springLidOpen() {
        guard !isPaused, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        lidSpring?.cancel()
        lidSpring = Task {
            let from = MenuBarIcon.lid(progress: 1, paused: false)
            for step in [0, 0.6, 1.1, 1] {
                menuIcon = MenuBarIcon.image(lid: from + (iconLid - from) * step)
                try? await Task.sleep(for: .milliseconds(75))
                if Task.isCancelled { return }
            }
        }
    }

    /// Jumps to the resting icon, for when the menu opens mid-spring.
    func settleIcon() {
        lidSpring?.cancel()
        menuIcon = MenuBarIcon.image(lid: iconLid, glance: iconGlance)
    }

    private func refreshMenuText() {
        let text = isPaused || clock.isIdle ? "" : String(localized: "\(Int((clock.remaining / 60).rounded(.up)))m", locale: .blinky)
        if text != menuBarText { menuBarText = text }
        let days = Prefs.streaks ? Streak.load().current(on: Date()) : 0
        let line = days > 0 ? String(localized: "\(Streak.title(for: days)): \(days)-day streak", locale: .blinky) : nil
        if line != streakLine { streakLine = line }
    }

    // MARK: System

    private static var sessionIsVisible: Bool {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?[kCGSessionOnConsoleKey] as? Bool ?? true && !PrayerReminders.screenIsLocked
    }

    static func secondsSinceTyping() -> TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
    }

    private func observeSystem() {
        let ws = NSWorkspace.shared.notificationCenter
        let dnc = DistributedNotificationCenter.default()
        let events: [(NotificationCenter, Notification.Name, Absence.Reason, Bool)] = [
            (ws, NSWorkspace.willSleepNotification, .asleep, true), (ws, NSWorkspace.didWakeNotification, .asleep, false),
            (ws, NSWorkspace.screensDidSleepNotification, .asleep, true), (ws, NSWorkspace.screensDidWakeNotification, .asleep, false),
            (dnc, Notification.Name("com.apple.screenIsLocked"), .locked, true),
            (dnc, Notification.Name("com.apple.screenIsUnlocked"), .locked, false),
            (dnc, Notification.Name("com.apple.screensaver.didstart"), .screenSaver, true),
            (dnc, Notification.Name("com.apple.screensaver.didstop"), .screenSaver, false),
            (ws, NSWorkspace.sessionDidResignActiveNotification, .switchedOut, true),
            (ws, NSWorkspace.sessionDidBecomeActiveNotification, .switchedOut, false),
        ]
        for (center, name, reason, away) in events {
            // The app observes for its whole life, so the tokens are never removed.
            _ = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { away ? self?.wentAway(reason) : self?.cameBack([reason]) }
            }
        }
    }

    /// Something else takes the screen. A prayer card comes back afterwards, since its reminder is never repeated.
    private func clearPeek() {
        if peek.style?.isPrayer == true { prayers.cardInterrupted() }
        peek.hide()
    }

    private func wentAway(_ reason: Absence.Reason) {
        // The silence that led here was time away too, unless it was a call or film.
        absence.begin(reason, at: Date() - clock.countedIdle(input.idleSeconds, focused: FocusGuard.shouldDefer))
        clearPeek()
        if session != nil { closeOverlay() }
    }

    private func cameBack(_ ended: Set<Absence.Reason>) {
        guard let away = absence.end(ended, at: Date()) else { return }
        clock.returned(after: away, breakLength: Prefs.breakLength)
        updateIcon()
    }

    private func notifyDeferred() {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Eye break")
        content.body = Say.deferred
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "deferred", content: content, trigger: nil))
    }

    private func play(_ name: String) {
        guard Prefs.sound else { return }
        NSSound(named: name)?.play()
    }
}
