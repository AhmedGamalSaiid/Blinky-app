import Adhan
import AppKit
import CoreLocation
import Observation
import UserNotifications

extension Prefs {
    static var prayers: Bool { UserDefaults.standard.bool(forKey: "prayers") }

    /// nil until there is a location.
    static var prayerSettings: PrayerSettings? {
        let d = UserDefaults.standard
        guard let place = d.array(forKey: "prayerPlace") as? [Double], place.count == 2 else { return nil }
        var s = PrayerSettings(latitude: place[0], longitude: place[1],
                               method: CalculationMethod(rawValue: d.string(forKey: "prayerMethod") ?? "") ?? regionMethod,
                               hanafiAsr: d.bool(forKey: "prayerHanafi"))
        for prayer in Prayer.allCases { s.adjustments[prayer] = d.integer(forKey: "prayerAdjust-\(prayer.rawValue)") }
        return s
    }
    static var regionMethod: CalculationMethod { PrayerTimetable.defaultMethod(region: Locale.current.region?.identifier) }

    /// Rounded to 0.1° (about 11 km): enough for prayer times, too coarse to say where someone lives.
    static func savePrayerPlace(latitude: Double, longitude: Double) {
        func rounded(_ x: Double) -> Double { (x * 10).rounded() / 10 }
        UserDefaults.standard.set([rounded(latitude), rounded(longitude)], forKey: "prayerPlace")
        UserDefaults.standard.set(TimeZone.current.identifier, forKey: "prayerTimeZone")
    }
}

extension UNAuthorizationOptions {
    /// What Blinky asks for, wherever it asks: macOS shows the prompt only once, so asking for less first
    /// would leave the prayer chime off for good.
    static let blinky: UNAuthorizationOptions = [.alert, .sound]
}

/// The optional prayer reminders. Does nothing at all until turned on in Settings.
@Observable
final class PrayerReminders: NSObject {
    enum PlaceStatus { case idle, locating, denied, failed }

    private(set) var clock = PrayerClock()
    private(set) var placeStatus = PlaceStatus.idle
    private(set) var settings: PrayerSettings?
    private(set) var timeZoneMoved = false

    @ObservationIgnored var onRemind: (String, PrayerScene) -> Void = { _, _ in }  // a visual hint next to the notification
    @ObservationIgnored var onAsk: (PrayerWindow) -> Void = { _ in }    // the notification itself was clicked
    @ObservationIgnored var onAnswer: (Bool, PrayerWindow) -> Void = { _, _ in }  // one of the notification's buttons
    @ObservationIgnored var onSettled: (String) -> Void = { _ in }      // prayed, or the window ended
    @ObservationIgnored private var isOn = false
    @ObservationIgnored private var calculatedFor: (PrayerSettings?, Date, TimeZone)?
    @ObservationIgnored private var location: CLLocationManager?

    override init() {
        if let data = UserDefaults.standard.data(forKey: "prayerRecords") {
            clock = PrayerClock(records: (try? JSONDecoder().decode([PrayerClock.Record].self, from: data)) ?? [])
        }
        super.init()
    }

    /// Before launch finishes, so a click on a notification that starts the app still reaches us.
    func start() {
        guard Prefs.prayers else { return }
        isOn = true
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        func action(_ id: String, _ title: String) -> UNNotificationAction { UNNotificationAction(identifier: id, title: title) }
        center.setNotificationCategories([
            UNNotificationCategory(identifier: "prayer.checkIn", actions: [action("prayed", Messages.Prayers.yes), action("notYet", Messages.Prayers.notYet)], intentIdentifiers: []),
            UNNotificationCategory(identifier: "prayer.lastCall", actions: [action("prayed", Messages.Prayers.prayed)], intentIdentifiers: []),
        ])
        refresh(at: Date())
    }

    private func stop() {
        isOn = false
        location = nil
        placeStatus = .idle
        for record in clock.records where !record.ended { settle(record.key) }  // the records stay, so turning it back on never repeats a reminder
        clock.windows = []
        clock.dropCard()
        calculatedFor = nil
    }

    // MARK: Loop

    /// Called every second. `busy` is a break on screen, sleep or lock: hold, then show only what still fits.
    /// `idle` is seconds since you last touched the Mac yourself; from `awayAfter` on, even the notification waits.
    func tick(busy: Bool, idle: TimeInterval, awayAfter: TimeInterval) {
        guard Prefs.prayers else {
            if isOn { stop() }
            return
        }
        if !isOn { start() }
        let now = Date()
        refresh(at: now)
        var updated = clock
        let ended = updated.expire(at: now)
        if updated.records != clock.records { clock = updated }  // any write redraws Settings, so not every second
        if !ended.isEmpty {
            ended.forEach(settle)
            save()
        }
        let due = clock.due(at: now)
        guard !busy, due != nil || clock.hasHeldCard, !Self.screenIsLocked else { return }
        let deferring = FocusGuard.shouldDefer()
        if idle >= awayAfter && !deferring { return }  // nobody there. During a film or call, no input doesn't mean away.
        if let due {
            clock.markShown(due.step, for: due.window)
            save()
            post(due.step, for: due.window, at: now, quietly: deferring)
            clock.holdCard(due.step, for: due.window)
        }
        if !deferring, let card = clock.releaseCard(at: now, idle: idle) {
            onRemind(Messages.Prayers.hint(card.step, card.window, at: now), PrayerScene(step: card.step, card.window))
        }
    }

    /// Recalculates when the day, time zone, place or any setting changed, so sleep and clock changes need no special care.
    private func refresh(at now: Date) {
        let settings = Prefs.prayerSettings, zone = TimeZone.current
        let today = Calendar.current.startOfDay(for: now)
        if let c = calculatedFor, c.0 == settings, c.1 == today, c.2 == zone { return }
        calculatedFor = (settings, today, zone)
        self.settings = settings
        timeZoneMoved = settings != nil && UserDefaults.standard.string(forKey: "prayerTimeZone") != zone.identifier
        clock.windows = settings.map { PrayerTimetable.windows(around: now, settings: $0) } ?? []
    }

    /// A wake just before the lock screen appears can look like a return.
    static var screenIsLocked: Bool {
        (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool ?? false
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(clock.records), forKey: "prayerRecords")
    }

    // MARK: Answers

    /// Already answered, so the card waiting for a call to end has nothing left to ask.
    func notYet() { clock.dropCard() }

    func cardInterrupted() { clock.reholdCard() }

    func setPrayed(_ prayed: Bool, for window: PrayerWindow) {
        clock.setPrayed(prayed, for: window)
        save()
        if prayed { settle(window.key) }
    }

    fileprivate func answer(_ action: String, key: String) {
        refresh(at: Date())
        // An answer to an old notification, after the window ended, changes nothing.
        guard let window = clock.current(at: Date()), window.key == key, !clock.isPrayed(window) else { return }
        switch action {
        case "prayed": onAnswer(true, window)
        case "notYet": onAnswer(false, window)
        case UNNotificationDefaultActionIdentifier: onAsk(window)
        default: break  // dismissing, like "Not yet", just waits for the last call
        }
    }

    // MARK: Notifications

    private func post(_ step: PrayerStep, for window: PrayerWindow, at now: Date, quietly: Bool) {
        let content = UNMutableNotificationContent()
        (content.title, content.body) = Messages.Prayers.notification(step, window, at: now)
        content.userInfo = ["key": window.key]
        if step != .adhan { content.categoryIdentifier = "prayer.\(step)" }
        if Prefs.sound && !quietly { content.sound = UNNotificationSound(named: UNNotificationSoundName("ChimeStart.wav")) }
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: Self.identifiers(window.key))
        center.add(UNNotificationRequest(identifier: "\(window.key)-\(step)", content: content, trigger: nil))
    }

    private static func identifiers(_ key: String) -> [String] { PrayerStep.allCases.map { "\(key)-\($0)" } }

    private func settle(_ key: String) {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: Self.identifiers(key))
        onSettled(key)
    }

    // MARK: Location

    /// One reduced-accuracy fix, then location services are let go.
    func locate() {
        let manager = CLLocationManager()
        manager.desiredAccuracy = kCLLocationAccuracyReduced
        location = manager
        placeStatus = .locating
        manager.delegate = self  // calls locationManagerDidChangeAuthorization, which continues from here
    }

    fileprivate func authorizationChanged() {
        guard let location else { return }
        switch location.authorizationStatus {
        case .notDetermined: location.requestWhenInUseAuthorization()
        case .denied, .restricted: finishLocating(.denied)
        default: location.requestLocation()
        }
    }

    fileprivate func located(_ place: CLLocationCoordinate2D?) {
        guard location != nil else { return }
        if let place { Prefs.savePrayerPlace(latitude: place.latitude, longitude: place.longitude) }
        finishLocating(place == nil ? .failed : .idle)
    }

    private func finishLocating(_ status: PlaceStatus) {
        location = nil
        placeStatus = status
        calculatedFor = nil
        refresh(at: Date())
    }

    func setPlace(latitude: Double, longitude: Double) {
        Prefs.savePrayerPlace(latitude: latitude, longitude: longitude)
        finishLocating(.idle)
    }
}

// Both frameworks call back on the main thread here: the manager was made on it, and the center's calls hop to it.
extension PrayerReminders: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated { authorizationChanged() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let place = locations.last?.coordinate
        MainActor.assumeIsolated { located(place) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        let denied = (error as? CLError)?.code == .denied
        MainActor.assumeIsolated { denied ? finishLocating(.denied) : located(nil) }
    }
}

extension PrayerReminders: UNUserNotificationCenterDelegate {
    /// Shows prayer reminders even while one of Blinky's windows is in front. Others keep the system's default: hidden.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        notification.request.content.userInfo["key"] == nil ? [] : [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let key = response.notification.request.content.userInfo["key"] as? String else { return }
        let action = response.actionIdentifier
        await MainActor.run { answer(action, key: key) }
    }
}
