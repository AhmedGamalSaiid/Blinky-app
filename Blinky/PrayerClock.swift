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
/// Ended prayers stay remembered: changing a setting can move the current time back into one.
struct PrayerClock {
    struct Record: Equatable, Codable {
        let key: String
        var step = 0
        var prayed = false
        var ended = false  // its notifications were already cleaned up
    }

    /// After a wake or relaunch, how late "It's time for Dhuhr" still makes sense.
    static let adhanGrace: TimeInterval = 10 * 60
    /// A check-in this close to the last call is dropped. Also covers windows too short for both.
    static let minimumGap: TimeInterval = 10 * 60
    /// A card needs input this recent. It only stays 30 seconds, so at an empty desk nobody would see it.
    static let presence: TimeInterval = 8

    var windows: [PrayerWindow] = []
    private(set) var records: [Record] = []
    private var held: (window: PrayerWindow, step: PrayerStep)?
    private var released: (window: PrayerWindow, step: PrayerStep)?  // the last card shown, in case something cuts it short

    init(records: [Record] = []) { self.records = records }

    func current(at now: Date) -> PrayerWindow? { windows.first { $0.start <= now && now < $0.end } }
    func next(at now: Date) -> PrayerWindow? { windows.first { $0.start > now } }
    func isPrayed(_ window: PrayerWindow) -> Bool { record(for: window)?.prayed == true }
    private func record(for window: PrayerWindow) -> Record? { records.first { $0.key == window.key } }

    /// The one reminder to show now, or nil. Never a backlog: an older step that was missed stays missed.
    func due(at now: Date) -> (window: PrayerWindow, step: PrayerStep)? {
        guard let w = current(at: now), !isPrayed(w), let step = fitting(w, at: now) else { return nil }
        return step.rawValue > record(for: w)?.step ?? 0 ? (w, step) : nil
    }

    private func fitting(_ w: PrayerWindow, at now: Date) -> PrayerStep? {
        if now >= w.lastCall { return .lastCall }
        if now >= w.checkIn { return now <= w.lastCall - Self.minimumGap ? .checkIn : nil }
        return now < w.start + Self.adhanGrace ? .adhan : nil
    }

    /// The card waits for you, and for a call or film to end, then shows only the latest reminder, if that prayer is still open.
    mutating func holdCard(_ step: PrayerStep, for window: PrayerWindow) { held = (window, step) }
    var hasHeldCard: Bool { held != nil }
    mutating func dropCard() { (held, released) = (nil, nil) }
    /// A break or a lock took the screen while the card was up: show it again afterwards.
    mutating func reholdCard() { held = held ?? released }
    mutating func releaseCard(at now: Date, idle: TimeInterval = 0) -> (window: PrayerWindow, step: PrayerStep)? {
        guard idle < Self.presence else { return nil }
        defer { held = nil }
        guard let held, current(at: now)?.key == held.window.key, !isPrayed(held.window) else { return nil }
        // Like due(): "It's time for Dhuhr" only makes sense shortly after the adhan.
        if held.step == .adhan && now >= held.window.start + Self.adhanGrace { return nil }
        released = held
        return held
    }

    mutating func markShown(_ step: PrayerStep, for window: PrayerWindow) {
        update(window) { $0.step = max($0.step, step.rawValue) }
    }

    /// Undoing skips the check-in, since they just told us, but keeps the last call.
    mutating func setPrayed(_ prayed: Bool, for window: PrayerWindow) {
        update(window) {
            $0.prayed = prayed
            if !prayed { $0.step = max($0.step, PrayerStep.checkIn.rawValue) }
        }
    }

    private mutating func update(_ window: PrayerWindow, _ change: (inout Record) -> Void) {
        var record = record(for: window) ?? Record(key: window.key)
        change(&record)
        records.removeAll { $0.key == window.key }
        records.append(record)
    }

    /// Returns the prayers whose windows just ended, so their notifications can be removed.
    /// Their records are only forgotten once the timetable has moved past them.
    mutating func expire(at now: Date) -> [String] {
        let currentKey = current(at: now)?.key
        let justEnded = records.filter { !$0.ended && $0.key != currentKey }.map(\.key)
        for i in records.indices { records[i].ended = records[i].key != currentKey }
        if !windows.isEmpty {
            let known = Set(windows.map(\.key))
            records.removeAll { !known.contains($0.key) }
        }
        return justEnded
    }
}
