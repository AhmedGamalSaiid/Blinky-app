import AppKit
import Testing
@testable import Blinky

/// Advances one second at a time until a break is due, ignoring the warning.
private func runToBreak(_ clock: inout BreakClock, longBreaks: Bool = true) -> BreakClock.Event? {
    for _ in 0..<100_000 {
        let event = clock.advance(by: 1, idle: 0, longBreaks: longBreaks)
        if case .breakDue? = event { return event }
    }
    return nil
}

struct BreakClockTests {
    @Test func warnsTenSecondsBeforeThenBreaks() {
        var clock = BreakClock(interval: 30)
        #expect(clock.advance(by: 19, idle: 0) == nil)
        #expect(clock.advance(by: 1, idle: 0) == .warning)
        #expect(clock.advance(by: 5, idle: 0) == nil)  // warns only once
        #expect(clock.advance(by: 5, idle: 0) == .breakDue(long: false))
    }

    @Test func idlePausesThenRestartsFresh() {
        var clock = BreakClock(interval: 100)
        _ = clock.advance(by: 60, idle: 0)
        #expect(clock.advance(by: 30, idle: 301) == nil)
        #expect(clock.isIdle)
        #expect(clock.remaining == 40)  // idle time doesn't count down
        #expect(clock.advance(by: 1, idle: 0) == .cameBack)
        #expect(clock.remaining == 100)
        #expect(clock.activeSinceLongBreak == 0)
    }

    @Test func hourlyBreaksAlternateWithStretches() {
        var clock = BreakClock(interval: 3600)
        for long in [false, true, false, true] {
            #expect(runToBreak(&clock) == .breakDue(long: long))
            clock.finishBreak(long: long)
        }
    }

    @Test func stretchIntervalMatchesWhatTheClockDoes() {
        for (minutes, expected) in [(15.0, 60.0), (20, 60), (25, 75), (30, 60), (45, 90), (60, 120)] {
            var clock = BreakClock(interval: minutes * 60)
            var breaks = 1.0
            while runToBreak(&clock) == .breakDue(long: false) {
                clock.finishBreak(long: false)
                breaks += 1
            }
            #expect(breaks * minutes == expected && clock.stretchInterval == expected * 60, "\(minutes)")
        }
    }

    @Test func asksAfterThreeIdleMinutesThenPauses() {
        var clock = BreakClock(interval: 600)
        _ = clock.advance(by: 100, idle: 179)
        #expect(clock.advance(by: 1, idle: 180) == .stillThere)
        #expect(clock.advance(by: 1, idle: 181) == nil)  // asks only once
        #expect(clock.advance(by: 1, idle: 0) == .cameBack)  // answered in time
        #expect(clock.remaining == 500)  // the countdown held while asking

        #expect(clock.advance(by: 1, idle: 180) == .stillThere)
        #expect(!clock.isIdle)
        #expect(clock.advance(by: 1, idle: 210) == nil)  // no answer
        #expect(clock.isIdle)
        #expect(clock.advance(by: 1, idle: 0) == .cameBack)
        #expect(!clock.isIdle)
        #expect(clock.remaining == 500)  // carries on where it left off
        #expect(clock.advance(by: 1, idle: 0) == nil)
        #expect(clock.remaining == 499)
    }

    @Test func stretchBreakAfterAnHourOfScreenTime() {
        var clock = BreakClock(interval: 1200)
        for _ in 0..<2 {
            #expect(runToBreak(&clock) == .breakDue(long: false))
            clock.finishBreak(long: false)
        }
        #expect(runToBreak(&clock) == .breakDue(long: true))
        clock.finishBreak(long: true)
        #expect(clock.activeSinceLongBreak == 0)
        #expect(clock.remaining == 1200)
    }

    @Test func stretchBreaksCanBeTurnedOff() {
        var clock = BreakClock(interval: 1200)
        for _ in 0..<8 {
            #expect(runToBreak(&clock, longBreaks: false) == .breakDue(long: false))
            clock.finishBreak(long: false)
        }
    }

    @Test func snoozeRunsAShortCycleAndWarnsAgain() {
        var clock = BreakClock(interval: 1200)
        _ = runToBreak(&clock)
        clock.startCycle(length: 300)
        #expect(clock.remaining == 300)
        #expect(clock.advance(by: 290, idle: 0) == .warning)
        #expect(clock.advance(by: 10, idle: 0) == .breakDue(long: false))
    }

    @Test func dueBreakWaitsForTypingToStop() {
        var clock = BreakClock(interval: 30)
        _ = clock.advance(by: 29, idle: 0)
        #expect(clock.advance(by: 1, idle: 0, sinceTyping: 0.5) == nil)  // due, but typing
        #expect(clock.advance(by: 1, idle: 0, sinceTyping: 1) == nil)
        #expect(clock.remaining == 0)
        #expect(clock.advance(by: 1, idle: 0, sinceTyping: 2) == .breakDue(long: false))  // paused 2s
    }

    @Test func typingNeverHoldsABreakPastThirtySeconds() {
        var clock = BreakClock(interval: 30)
        _ = clock.advance(by: 30, idle: 0, sinceTyping: 0)
        for _ in 0..<29 { #expect(clock.advance(by: 1, idle: 0, sinceTyping: 0) == nil) }
        #expect(clock.advance(by: 1, idle: 0, sinceTyping: 0) == .breakDue(long: false))
        clock.finishBreak(long: false)
        // The wait resets with the next cycle.
        _ = clock.advance(by: 30, idle: 0, sinceTyping: 0)
        #expect(clock.advance(by: 1, idle: 0, sinceTyping: 0) == nil)
    }

    @Test func shorterIntervalClampsTheCountdown() {
        var clock = BreakClock(interval: 1200)
        clock.interval = 600
        #expect(clock.remaining == 600)
        #expect(clock.progress == 0)
    }
}

struct StreakTests {
    let cal = Calendar(identifier: .gregorian)
    func day(_ n: Int) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + Double(n) * 86_400) }

    @Test func countsConsecutiveDaysOncePerDay() {
        var s = Streak()
        s.record(day(0), calendar: cal)
        s.record(day(0).addingTimeInterval(3600), calendar: cal)
        s.record(day(1), calendar: cal)
        s.record(day(2), calendar: cal)
        #expect(s.days == 3)
        #expect(s.current(on: day(3), calendar: cal) == 3)  // today not done yet, streak still alive
        #expect(s.current(on: day(4), calendar: cal) == 0)
    }

    @Test func gapStartsOver() {
        var s = Streak(days: 9, lastDay: cal.startOfDay(for: day(0)))
        s.record(day(5), calendar: cal)
        #expect(s.days == 1)
    }

    @Test func titlesClimb() {
        #expect(Streak.title(for: 1) == "Casual Blinker")
        #expect(Streak.title(for: 3) == "Eye Ninja")
        #expect(Streak.title(for: 30) == "Legendary Far-Looker")
    }
}

struct MessagesTests {
    @Test func enoughShortJokes() {
        #expect(Messages.breaks.count >= 30)
        let all = Messages.breaks + Messages.stretches + Messages.snoozes + Messages.done
        for line in all {
            #expect(line.count <= 90, "Too long for one line: \(line)")
            #expect(!line.contains("\n"))
        }
        #expect(Set(Messages.breaks).count == Messages.breaks.count)
    }

    @Test func everyLineHasArabic() throws {
        let ar = try #require(Bundle.main.path(forResource: "ar", ofType: "lproj").flatMap(Bundle.init(path:)))
        let all = Messages.breaks + Messages.stretches + Messages.snoozes + Messages.done
        let arabic = all.map { ar.localizedString(forKey: $0, value: nil, table: nil) }
        for (en, line) in zip(all, arabic) { #expect(line != en, "No Arabic for: \(en)") }
        #expect(Set(arabic).count == arabic.count)
    }
}

struct HorizonSceneTests {
    @Test func sunRunsFromOneEndOfTheArcToTheOther() {
        #expect(HorizonScene.sunPoint(0) == CGPoint(x: 150, y: 420))
        #expect(HorizonScene.sunPoint(0.5) == CGPoint(x: 640, y: 240))
        #expect(HorizonScene.sunPoint(1) == CGPoint(x: 1130, y: 420))
    }
}

@MainActor struct OverlayTests {
    @Test func longTitlesUseTheSmallerSize() {
        #expect(OverlayView.titleSize(String(repeating: "a", count: 40)) == 34)
        #expect(OverlayView.titleSize(String(repeating: "a", count: 41)) == 30)
    }
}

@MainActor struct PeekTests {
    @Test func oneClickClosesTheBubble() throws {
        let panel = PeekPanel(contentRect: NSRect(x: 0, y: 0, width: 10, height: 10), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        var clicks = 0
        panel.onClick = { clicks += 1 }
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            panel.sendEvent(try #require(NSEvent.mouseEvent(with: type, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber,
                                                            context: nil, eventNumber: 0, clickCount: 1, pressure: 1)))
        }
        #expect(clicks == 1)
    }

    @Test func replyMoodFollowsSnoozeCount() {
        #expect(PeekStyle.replyMood(1, serious: false) == .idle)
        #expect(PeekStyle.replyMood(2, serious: false) == .sleepy(0.62))
        #expect(PeekStyle.replyMood(4, serious: false) == .sleepy(0.62))
        #expect(PeekStyle.replyMood(5, serious: false) == .asleep)
        #expect(PeekStyle.replyMood(9, serious: true) == .idle)
    }
}

@MainActor struct MenuBarIconTests {
    @Test func lidStepsAcrossTheCycle() {
        #expect(MenuBarIcon.lid(progress: 0, paused: false) == MenuBarIcon.awake)
        #expect(MenuBarIcon.lid(progress: 0.5, paused: false) == MenuBarIcon.awake + 3 * 0.09)
        #expect(MenuBarIcon.lid(progress: 1, paused: false) == MenuBarIcon.awake + 6 * 0.09)
        #expect(MenuBarIcon.lid(progress: 0.5, paused: true) == 1)
    }
}
