import CoreGraphics
import Foundation
import Testing
@testable import Blinky

/// Works up to `left` seconds before the break, then walks away without touching the Mac again.
/// Returns the clock and everything it said during `away` seconds of silence.
private func leave(with left: TimeInterval, for away: Int, interval: TimeInterval = 1200) -> (BreakClock, [BreakClock.Event]) {
    var clock = BreakClock(interval: interval)
    while clock.remaining > left { _ = clock.advance(by: 1, idle: 0) }
    var events: [BreakClock.Event] = []
    for second in stride(from: 1, through: away, by: 1) {
        if let e = clock.advance(by: 1, idle: TimeInterval(second)) { events.append(e) }
    }
    return (clock, events)
}

private func isBreak(_ event: BreakClock.Event) -> Bool { if case .breakDue = event { true } else { false } }

struct AwayTests {
    /// The bug: leaving with less than 3 minutes on the countdown started the break at an empty desk.
    @Test(arguments: [10.0, 60, 179, 600], [300.0, 1200, 3600])
    func noBreakStartsAtAnEmptyDesk(left: TimeInterval, interval: TimeInterval) {
        guard left < interval else { return }
        let (_, events) = leave(with: left, for: 40 * 60, interval: interval)
        #expect(!events.contains(where: isBreak))
    }

    @Test func noStretchStartsAtAnEmptyDesk() {
        var clock = BreakClock(interval: 1200)
        for _ in 0..<2 {
            while clock.remaining > 0 { _ = clock.advance(by: 1, idle: 0) }
            clock.finishBreak(long: false)
        }
        while clock.remaining > 60 { _ = clock.advance(by: 1, idle: 0) }
        for second in 1...600 {
            let event = clock.advance(by: 1, idle: TimeInterval(second))
            #expect(event.map(isBreak) != true, "after \(second) s away")
            if event.map(isBreak) == true { return }
        }
    }

    /// Back after 4 minutes with a break almost due: those 4 minutes were the break.
    @Test func noBreakRightAfterAFourMinuteAbsence() {
        var (clock, _) = leave(with: 200, for: 240)  // pauses with 20 s left
        for _ in 0..<60 {
            let event = clock.advance(by: 1, idle: 0)
            #expect(event.map(isBreak) != true)
            if event.map(isBreak) == true { return }
        }
    }

    // MARK: A due break waits for you

    @Test func dueBreakAsksOnceThenStartsAtTheFirstTouch() {
        var (clock, events) = leave(with: 60, for: 100)
        #expect(events == [.warning, .stillThere])
        #expect(clock.remaining == 0 && !clock.isIdle)
        #expect(clock.advance(by: 1, idle: 0) == .cameBack)
        #expect(clock.advance(by: 1, idle: 1) == .breakDue(long: false))
    }

    /// Reading quietly: a touch every 97 seconds, so a break is late by 97 seconds at most.
    @Test func quietReaderStillGetsEveryBreak() {
        var clock = BreakClock(interval: 1200)
        var breaks = 0
        for second in 1...(2 * 3600) {
            if let e = clock.advance(by: 1, idle: TimeInterval(second % 97)), isBreak(e) {
                breaks += 1
                clock.finishBreak(long: false)
            }
        }
        #expect(breaks == 5)
    }

    @Test func recentInputStartsTheBreakOnTime() {
        var (clock, _) = leave(with: 7, for: 6)
        #expect(clock.advance(by: 1, idle: 7) == .breakDue(long: false))
    }

    /// An earlier long rest must not be remembered when a later question is answered.
    @Test func answeringAfterAnEarlierRestKeepsTheDueBreak() {
        var (clock, _) = leave(with: 600, for: 400)
        #expect(clock.advance(by: 1, idle: 0) == .cameBack)
        while clock.remaining > 20 { _ = clock.advance(by: 1, idle: 0) }
        for second in 1...30 { _ = clock.advance(by: 1, idle: TimeInterval(second)) }
        #expect(clock.advance(by: 1, idle: 0) == .cameBack)
        #expect(clock.advance(by: 1, idle: 0) == .breakDue(long: false))
    }

    // MARK: Coming back

    @Test(arguments: [(60, 0.0), (180, 0), (240, 1200), (300, 1200), (1800, 1200)])
    func returningWithABreakDue(away: Int, remaining: TimeInterval) {
        var (clock, _) = leave(with: 60, for: away)
        #expect(clock.advance(by: 1, idle: 0) == .cameBack)
        #expect(clock.remaining == remaining)
    }

    @Test(arguments: [(60, 540.0), (180, 421), (240, 421), (300, 1200), (1800, 1200)])
    func returningWithTenMinutesLeft(away: Int, remaining: TimeInterval) {
        var (clock, _) = leave(with: 600, for: away)
        _ = clock.advance(by: 0, idle: 0)
        #expect(clock.remaining == remaining)
    }

    /// Four minutes rest the eyes but aren't a stretch, so the hour of screen time still stands.
    @Test func shortAbsenceKeepsTheStretchOwed() {
        var clock = BreakClock(interval: 1200)
        for _ in 0..<2 {
            while clock.remaining > 0 { _ = clock.advance(by: 1, idle: 0) }
            clock.finishBreak(long: false)
        }
        while clock.remaining > 60 { _ = clock.advance(by: 1, idle: 0) }
        for second in 1...240 { _ = clock.advance(by: 1, idle: TimeInterval(second)) }
        #expect(clock.advance(by: 1, idle: 0) == .cameBack)
        #expect(clock.remaining == 1200)
        var next: BreakClock.Event?
        while next.map(isBreak) != true { next = clock.advance(by: 1, idle: 0) }
        #expect(next == .breakDue(long: true))
    }

    @Test func snoozeRunningOutWhileAwayWaits() {
        var clock = BreakClock(interval: 1200)
        clock.startCycle(length: 300)
        while clock.remaining > 30 { _ = clock.advance(by: 1, idle: 0) }
        for second in 1...170 { #expect(clock.advance(by: 1, idle: TimeInterval(second)).map(isBreak) != true) }
    }

    // MARK: Calls and films

    @Test func breakDuringACallIsStillDue() {
        var clock = BreakClock(interval: 1200)
        var breaks = 0
        for second in 1...1200 {
            let event = clock.advance(by: 1, idle: TimeInterval(second), focused: { true })
            #expect(event != .stillThere)
            if event.map(isBreak) == true { breaks += 1 }
        }
        #expect(breaks == 1)  // AppModel turns it into the quiet notification
    }

    /// The other side hangs up at an empty desk: idle starts over, but the break still needs a sign of you.
    @Test(arguments: [2, 60, 170]) func noBreakAfterACallEndsAtAnEmptyDesk(left: Int) {
        var clock = BreakClock(interval: 1200)
        for second in 1...2400 {
            let event = clock.advance(by: 1, idle: TimeInterval(second), focused: { second < 1200 - left })
            #expect(event.map(isBreak) != true, "at \(second)")
            if event.map(isBreak) == true { return }
        }
    }
}

struct AbsenceTests {
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func wakingWhileLockedIsStillAway() {
        var absence = Absence()
        absence.begin(.locked, at: start)
        absence.begin(.asleep, at: start + 5)
        #expect(absence.end([.asleep], at: start + 100) == nil)
        #expect(absence.reasons == [.locked])
        #expect(absence.end([.locked], at: start + 400) == 400)  // from the first reason, not the last
    }

    /// Both didWake and screensDidWake arrive; only the first is a return.
    @Test func aSecondWakeIsNotASecondReturn() {
        var absence = Absence()
        absence.begin(.asleep, at: start)
        #expect(absence.end([.asleep], at: start + 60) == 60)
        #expect(absence.end([.asleep], at: start + 61) == nil)
    }

    @Test(arguments: [Absence.Reason.screenSaver, .switchedOut]) func otherWaysToLeave(reason: Absence.Reason) {
        var absence = Absence()
        absence.begin(reason, at: start)
        #expect(!absence.reasons.isEmpty)
        #expect(absence.end([reason], at: start + 30) == 30)
    }

    @Test(arguments: [(5.0, 700.0, 500.0), (60, 1200, 500), (300, 1200, 0)])
    func timeAwayCountsByItsLength(away: TimeInterval, remaining: TimeInterval, active: TimeInterval) {
        var clock = BreakClock(interval: 1200)
        _ = clock.advance(by: 500, idle: 0)
        clock.returned(after: away, breakLength: 20)
        #expect(clock.remaining == remaining)
        #expect(clock.activeSinceLongBreak == active)
    }
}

struct InputWatchTests {
    /// Mouse Jiggler's events, as recorded: they reset the system's idle time but name their sender.
    @Test func eventsFromAnotherAppAreNotYou() throws {
        let event = try #require(CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: .zero, mouseButton: .left))
        event.setIntegerValueField(.eventSourceUnixProcessID, value: 30187)
        #expect(!InputWatch.isReal(event))
        event.setIntegerValueField(.eventSourceUnixProcessID, value: 0)
        #expect(InputWatch.isReal(event))
    }
}
