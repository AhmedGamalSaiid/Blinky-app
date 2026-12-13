import Foundation

enum Prayer: String, CaseIterable, Codable { case fajr, dhuhr, asr, maghrib, isha }

/// The three reminders a prayer can get, in order.
enum PrayerStep: Int, Codable, CaseIterable { case adhan = 1, checkIn, lastCall }

/// One prayer on one day: when it starts, and the end the last call counts down to.
/// Why these ends and delays: docs/research/prayer-times.md.
struct PrayerWindow: Equatable {
    let prayer: Prayer
    let day: DateComponents  // the Gregorian day the prayer started on, even if the window crosses midnight
    let isFriday: Bool
    let start, end: Date

    static let lastCallLead: TimeInterval = 20 * 60

    var key: String { "\(day.year!)-\(day.month!)-\(day.day!)-\(prayer.rawValue)" }
    var isJumuah: Bool { prayer == .dhuhr && isFriday }
    var lastCall: Date { end - Self.lastCallLead }
    var checkIn: Date {
        let minutes: Double = isJumuah ? 60 : prayer == .maghrib ? 20 : 30
        return start + minutes * 60
    }
    func minutesLeft(at now: Date) -> Int { max(1, Int(end.timeIntervalSince(now) / 60)) }
}

/// Which reminder fits right now, as pure logic: no timers or clocks inside, so tests can drive it.
/// Windows never overlap, so only the current prayer has to be remembered.
struct PrayerClock {
    struct Record: Equatable, Codable {
        let key: String
        var step = 0
        var prayed = false
    }

    /// After a wake or relaunch, how late "It's time for Dhuhr" still makes sense.
    static let adhanGrace: TimeInterval = 10 * 60
    /// A check-in this close to the last call is dropped. Also covers windows too short for both.
    static let minimumGap: TimeInterval = 10 * 60

    var windows: [PrayerWindow] = []
    private(set) var record: Record?

    init(record: Record? = nil) { self.record = record }

    func current(at now: Date) -> PrayerWindow? { windows.first { $0.start <= now && now < $0.end } }
    func next(at now: Date) -> PrayerWindow? { windows.first { $0.start > now } }
    func isPrayed(_ window: PrayerWindow) -> Bool { record?.key == window.key && record?.prayed == true }

    /// The one reminder to show now, or nil. Never a backlog: an older step that was missed stays missed.
    func due(at now: Date) -> (window: PrayerWindow, step: PrayerStep)? {
        guard let w = current(at: now), !isPrayed(w), let step = fitting(w, at: now) else { return nil }
        let shown = record?.key == w.key ? record!.step : 0
        return step.rawValue > shown ? (w, step) : nil
    }

    private func fitting(_ w: PrayerWindow, at now: Date) -> PrayerStep? {
        if now >= w.lastCall { return .lastCall }
        if now >= w.checkIn { return now <= w.lastCall - Self.minimumGap ? .checkIn : nil }
        return now < w.start + Self.adhanGrace ? .adhan : nil
    }

    mutating func markShown(_ step: PrayerStep, for window: PrayerWindow) {
        if record?.key != window.key { record = Record(key: window.key) }
        record!.step = max(record!.step, step.rawValue)
    }

    /// Undoing skips the check-in, since they just told us, but keeps the last call.
    mutating func setPrayed(_ prayed: Bool, for window: PrayerWindow) {
        if record?.key != window.key { record = Record(key: window.key) }
        record!.prayed = prayed
        if !prayed { record!.step = max(record!.step, PrayerStep.checkIn.rawValue) }
    }

    /// Forgets a prayer whose window is over. Returns its key so its notifications can be removed.
    mutating func expire(at now: Date) -> String? {
        guard let key = record?.key, current(at: now)?.key != key else { return nil }
        record = nil
        return key
    }
}
