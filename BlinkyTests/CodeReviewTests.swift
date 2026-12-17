import Foundation
import Testing
import UserNotifications
@testable import Blinky

/// Regression tests from a code review of `main`.

private let riyadh = TimeZone(identifier: "Asia/Riyadh")!
private let makkah = PrayerSettings(latitude: 21.4, longitude: 39.8, method: .ummAlQura)

private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int, _ zone: TimeZone = riyadh) -> Date {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = zone
    return c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}

/// Minutes from Maghrib's start to Isha's start on a Gregorian day in Makkah.
private func ishaGap(_ y: Int, _ m: Int, _ d: Int, _ settings: PrayerSettings = makkah) -> Double {
    let w = PrayerTimetable.windows(around: at(y, m, d, 12, 0), settings: settings, timeZone: riyadh)
    let maghrib = w.first { $0.prayer == .maghrib && $0.day.day == d }!
    let isha = w.first { $0.prayer == .isha && $0.day.day == d }!
    return isha.start.timeIntervalSince(maghrib.start) / 60
}

/// The Hijri month at noon on a Gregorian day, by the Umm al-Qura calendar.
private func hijriMonth(_ y: Int, _ m: Int, _ d: Int) -> Int {
    var hijri = Calendar(identifier: .islamicUmmAlQura)
    hijri.timeZone = riyadh
    return hijri.component(.month, from: at(y, m, d, 12, 0))
}

struct RamadanIshaTests {
    /// Ramadan 1448 starts on 8 February 2027 (see PrayerSceneTests.ramadanStartsAndEndsAtSunset).
    @Test func middleOfRamadanHasTheLongerIsha() {
        #expect(ishaGap(2027, 2, 20) == 120)
        #expect(ishaGap(2027, 1, 20) == 90)
    }

    @Test func onlyUmmAlQuraChangesInRamadan() {
        var dubai = makkah
        dubai.method = .dubai
        // Dubai's Isha follows the sun's angle, so it drifts a little with the season but never jumps by 30.
        #expect(abs(ishaGap(2027, 1, 20, dubai) - ishaGap(2027, 2, 20, dubai)) < 5)
    }

    /// Isha belongs to the Islamic day that starts at sunset, so the evening of 7 February is already Ramadan.
    @Test func firstNightOfRamadanHasTheLongerIsha() {
        #expect(hijriMonth(2027, 2, 7) == 8 && hijriMonth(2027, 2, 8) == 9)  // the fixture is what we think it is
        #expect(ishaGap(2027, 2, 7) == 120)
        #expect(ishaGap(2027, 2, 6) == 90)
    }

    /// The evening before Eid is already Shawwal, so Isha is back to 90 minutes.
    @Test func eveOfEidHasTheShorterIsha() throws {
        let eid = try #require((1...15).first { hijriMonth(2027, 3, $0) == 10 })
        let eve = eid - 1
        #expect(hijriMonth(2027, 3, eve) == 9)
        #expect(ishaGap(2027, 3, eve) == 90)
        #expect(ishaGap(2027, 3, eve - 1) == 120)
    }

    /// Maghrib ends at twilight and Isha's adhan may come up to 30 minutes later in Ramadan, never more.
    @Test func maghribToIshaGapNeverExceedsTheRamadanDelay() {
        for (m, d) in [(2, 6), (2, 7), (2, 8), (3, 7), (3, 8), (3, 9)] {
            let w = PrayerTimetable.windows(around: at(2027, m, d, 12, 0), settings: makkah, timeZone: riyadh)
            let maghrib = w.first { $0.prayer == .maghrib && $0.day.day == d }!
            let isha = w.first { $0.prayer == .isha && $0.day.day == d }!
            var c = PrayerClock()
            c.windows = w
            #expect(isha.start.timeIntervalSince(maghrib.end) <= 30 * 60, "\(m)/\(d)")
            #expect(c.current(at: maghrib.start + 60)?.prayer == .maghrib, "\(m)/\(d)")
        }
    }
}

struct HeldCardTests {
    let noon = Date(timeIntervalSince1970: 1_800_000_000)

    func clock(minutes: Double = 75) -> PrayerClock {
        var c = PrayerClock()
        c.windows = [PrayerWindow(prayer: .maghrib, day: DateComponents(year: 2027, month: 1, day: 15), isFriday: false,
                                  start: noon, end: noon + minutes * 60)]
        return c
    }

    @Test func heldAdhanShowsWhenTheCallEndsSoon() {
        var c = clock()
        c.holdCard(.adhan, for: c.windows[0])
        #expect(c.releaseCard(at: noon + 5 * 60)?.step == .adhan)
    }

    @Test func heldCheckInAndLastCallStillShowLate() {
        var c = clock()
        c.holdCard(.checkIn, for: c.windows[0])
        #expect(c.releaseCard(at: noon + 40 * 60)?.step == .checkIn)
        c.holdCard(.lastCall, for: c.windows[0])
        #expect(c.releaseCard(at: c.windows[0].end - 60)?.step == .lastCall)
    }

    /// A 60-minute call from just before Maghrib: the adhan is held, the check-in is dropped for being too close
    /// to the last call, and the card should not say "It's time for Maghrib" 58 minutes late.
    @Test func heldAdhanIsDroppedAfterTheGrace() {
        var c = clock()
        c.holdCard(.adhan, for: c.windows[0])
        #expect(c.releaseCard(at: noon + 58 * 60) == nil)
        #expect(!c.hasHeldCard)
        c.holdCard(.adhan, for: c.windows[0])
        #expect(c.releaseCard(at: noon + PrayerClock.adhanGrace) == nil)  // the same edge as due()
        c.holdCard(.adhan, for: c.windows[0])
        #expect(c.releaseCard(at: noon + PrayerClock.adhanGrace - 1)?.step == .adhan)
    }

    @Test func releaseAlwaysClearsTheHold() {
        var c = clock()
        c.holdCard(.adhan, for: c.windows[0])
        _ = c.releaseCard(at: noon - 60)  // before the window: nothing to show
        #expect(!c.hasHeldCard)
        #expect(c.releaseCard(at: noon + 60) == nil)
    }
}

struct PrayerWindowTests {
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    func window(_ prayer: Prayer, friday: Bool = false, minutes: Double = 120) -> PrayerWindow {
        PrayerWindow(prayer: prayer, day: DateComponents(year: 2027, month: 1, day: 15), isFriday: friday,
                     start: start, end: start + minutes * 60)
    }

    @Test func lastCallIsTwentyMinutesBeforeTheEnd() {
        #expect(window(.asr).lastCall == start + 100 * 60)
    }

    @Test func checkInDependsOnThePrayer() {
        #expect(window(.dhuhr).checkIn == start + 30 * 60)
        #expect(window(.maghrib).checkIn == start + 20 * 60)
        #expect(window(.dhuhr, friday: true).checkIn == start + 60 * 60)
        #expect(window(.asr, friday: true).checkIn == start + 30 * 60)  // only Dhuhr becomes Jumu'ah
    }

    @Test func keyNamesTheDayAndPrayer() {
        #expect(window(.isha).key == "2027-1-15-isha")
    }

    @Test func minutesLeftNeverDropsBelowOne() {
        let w = window(.fajr)
        #expect(w.minutesLeft(at: w.end - 10) == 1)
        #expect(w.minutesLeft(at: w.end + 600) == 1)
        #expect(w.minutesLeft(at: w.end - 30 * 60) == 30)
    }

    @Test func nextSkipsTheCurrentWindow() {
        var c = PrayerClock()
        let dhuhr = window(.dhuhr)
        let asr = PrayerWindow(prayer: .asr, day: dhuhr.day, isFriday: false, start: dhuhr.end, end: dhuhr.end + 7200)
        c.windows = [dhuhr, asr]
        #expect(c.current(at: start + 60)?.prayer == .dhuhr)
        #expect(c.next(at: start + 60)?.prayer == .asr)
        #expect(c.current(at: dhuhr.end)?.prayer == .asr)  // windows are half-open
        #expect(c.next(at: asr.end) == nil)
    }
}

struct BreakClockEdgeTests {
    @Test func progressRunsFromZeroToOne() {
        var clock = BreakClock(interval: 100)
        #expect(clock.progress == 0)
        _ = clock.advance(by: 50, idle: 0)
        #expect(clock.progress == 0.5)
        _ = clock.advance(by: 80, idle: 0)
        #expect(clock.progress == 1)
    }

    @Test func shortIdleThatGetsAnAnswerDoesNotRestart() {
        var clock = BreakClock(interval: 600)
        _ = clock.advance(by: 100, idle: 0)
        #expect(clock.advance(by: 1, idle: 200) == .stillThere)
        #expect(clock.advance(by: 1, idle: 0) == .cameBack)
        #expect(clock.remaining == 500)
        #expect(clock.activeSinceLongBreak == 100)
    }

    @Test func idleBetweenPauseAndRestDoesNotRestart() {
        var clock = BreakClock(interval: 600)
        _ = clock.advance(by: 100, idle: 0)
        _ = clock.advance(by: 1, idle: 240)  // past idleLimit, short of restLimit
        #expect(clock.isIdle)
        #expect(clock.advance(by: 1, idle: 0) == .cameBack)
        #expect(clock.remaining == 500)
    }

    @Test func restartFreshClearsTheStretchCount() {
        var clock = BreakClock(interval: 1200)
        #expect(runToBreak(&clock) == .breakDue(long: false))
        clock.finishBreak(long: false)
        clock.restartFresh()
        // After a fresh start the next stretch needs a short break and an hour again.
        #expect(runToBreak(&clock) == .breakDue(long: false))
        clock.finishBreak(long: false)
        #expect(runToBreak(&clock) == .breakDue(long: false))
        clock.finishBreak(long: false)
        #expect(runToBreak(&clock) == .breakDue(long: true))
    }

    @Test func warnsAgainAfterEachNewCycle() {
        var clock = BreakClock(interval: 30)
        #expect(clock.advance(by: 20, idle: 0) == .warning)
        #expect(clock.advance(by: 10, idle: 0) == .breakDue(long: false))
        clock.finishBreak(long: false)
        #expect(clock.advance(by: 20, idle: 0) == .warning)
    }

    private func runToBreak(_ clock: inout BreakClock) -> BreakClock.Event? {
        for _ in 0..<100_000 {
            let event = clock.advance(by: 1, idle: 0)
            if case .breakDue? = event { return event }
        }
        return nil
    }
}

/// A long call or full-screen film with no input must not count as rest. (AppModel.tick)
struct FocusedIdleTests {
    @Test func idleDuringACallIsNotIdle() {
        var call = BreakClock(interval: 1200)
        #expect(call.countedIdle(45 * 60, focused: { true }) == 0)
        var away = BreakClock(interval: 1200)
        #expect(away.countedIdle(45 * 60, focused: { false }) == 45 * 60)
    }

    @Test func focusIsOnlyCheckedOnceIdleMatters() {
        var clock = BreakClock(interval: 1200)
        var asked = 0
        #expect(clock.countedIdle(30, focused: { asked += 1; return true }) == 30)
        #expect(asked == 0)
        #expect(clock.countedIdle(180, focused: { asked += 1; return true }) == 0)
        #expect(clock.countedIdle(181, focused: { asked += 1; return true }) == 1)  // not asked again for a while
        #expect(asked == 1)
    }

    /// The other side ends the call: idle counts from then, not from the last key press before the call.
    @Test func idleCountsFromTheEndOfACall() {
        var clock = BreakClock(interval: 1200)
        var inCall = true
        for second in 1...(45 * 60) { _ = clock.countedIdle(TimeInterval(second), focused: { inCall }) }
        inCall = false
        let afterCall = clock.countedIdle(45 * 60 + 10, focused: { inCall })
        #expect(afterCall < clock.askAfter)
        #expect(clock.countedIdle(45 * 60 + 400, focused: { inCall }) == 400)  // away since the call ended
        #expect(clock.countedIdle(2, focused: { inCall }) == 2)  // a key press starts over
    }

    /// The scenario from the review: a 45-minute call, then the first key press.
    @Test func aLongCallKeepsCountingTowardTheBreak() {
        var clock = BreakClock(interval: 1200)
        var events: [BreakClock.Event] = []
        for second in 1...(45 * 60) {
            let idle = clock.countedIdle(TimeInterval(second), focused: { true })
            if let e = clock.advance(by: 1, idle: idle) {
                events.append(e)
                if case .breakDue = e { clock.startCycle() }  // deferred, as AppModel does during a call
            }
        }
        #expect(!events.contains(.stillThere) && !events.contains(.cameBack))
        #expect(!clock.isIdle)
        #expect(clock.activeSinceLongBreak == 45 * 60)  // no fresh restart
    }
}

struct NotificationPermissionTests {
    /// macOS shows the prompt once, so every request must include sound or the prayer chime stays off.
    @Test func askForSoundWithAlerts() {
        #expect(UNAuthorizationOptions.blinky.contains(.alert))
        #expect(UNAuthorizationOptions.blinky.contains(.sound))
    }
}

struct StreakStorageTests {
    @Test func saveAndLoadRoundTrip() throws {
        let suite = "BlinkyTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        #expect(Streak.load(defaults) == Streak())
        let day = Calendar(identifier: .gregorian).startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        Streak(days: 4, lastDay: day).save(defaults)
        #expect(Streak.load(defaults) == Streak(days: 4, lastDay: day))
    }

    @Test func titleBoundaries() {
        #expect(Streak.title(for: 0) == "Casual Blinker")
        #expect(Streak.title(for: 2) == "Casual Blinker")
        #expect(Streak.title(for: 13) == "Eye Ninja")
        #expect(Streak.title(for: 14) == "Legendary Far-Looker")
    }
}
