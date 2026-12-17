import Foundation

/// The 20-20-20 cycle as pure logic: fed elapsed time and idle time, it says when to warn and when a break is due.
/// No timers or clocks inside, so tests can drive it.
struct BreakClock {
    enum Event: Equatable { case warning, breakDue(long: Bool), stillThere, cameBack }

    var interval: TimeInterval { didSet { remaining = min(remaining, interval) } }
    var warningLead: TimeInterval = 10
    var longBreakEvery: TimeInterval = 60 * 60
    var askAfter: TimeInterval = 3 * 60    // no input for this long: hold the countdown and ask
    var idleLimit: TimeInterval = 3.5 * 60  // no answer: pause
    var restLimit: TimeInterval = 5 * 60   // away this long counts as rest
    var typingGrace: TimeInterval = 2
    var maxTypingWait: TimeInterval = 30

    private(set) var remaining: TimeInterval
    private(set) var activeSinceLongBreak: TimeInterval = 0
    private(set) var isIdle = false
    private var hadShortBreak = false  // since the last stretch, so a 60-minute interval alternates
    private var asked = false
    private var rested = false
    private var warned = false
    private var typingWait: TimeInterval = 0
    private var focusSeenAtIdle: TimeInterval = 0  // the system's idle time when a call or film was last seen

    init(interval: TimeInterval) {
        self.interval = interval
        remaining = interval
    }

    /// How far through the current cycle we are, 0...1. Drives the sleepy menu bar eye.
    var progress: Double { min(1, max(0, 1 - remaining / interval)) }

    /// How often a stretch really comes: at the first break after `longBreakEvery`, and never twice in a row.
    var stretchInterval: TimeInterval { max(2, (longBreakEvery / interval).rounded(.up)) * interval }

    /// During a call or full-screen film, no input doesn't mean away, so it neither asks, pauses nor counts as rest.
    /// Idle is counted from the last input or the last time focus was seen, whichever is later, so a call
    /// the other side ends doesn't turn its silence into rest. `focused` asks the system, so it's checked
    /// only once the counted idle would matter: at most once per `askAfter` during a long call.
    mutating func countedIdle(_ idle: TimeInterval, focused: () -> Bool) -> TimeInterval {
        if idle < focusSeenAtIdle { focusSeenAtIdle = 0 }  // input since: start counting from it
        let counted = idle - focusSeenAtIdle
        guard counted >= askAfter, focused() else { return counted }
        focusSeenAtIdle = idle
        return 0
    }

    /// `sinceTyping` is seconds since the last key press: a due break holds while you type, up to `maxTypingWait`.
    mutating func advance(by dt: TimeInterval, idle: TimeInterval, sinceTyping: TimeInterval = .infinity,
                          longBreaks: Bool = true) -> Event? {
        if idle >= askAfter {
            rested = idle >= restLimit
            if idle >= idleLimit {
                isIdle = true
            } else if !asked {
                asked = true
                return .stillThere
            }
            return nil
        }
        if isIdle || asked {
            isIdle = false
            asked = false
            if rested { restartFresh() }  // otherwise carry on where we left off
            return .cameBack
        }
        let wasDue = remaining <= 0
        remaining = max(0, remaining - dt)
        activeSinceLongBreak += dt
        if remaining <= 0 {
            if wasDue { typingWait += dt }
            if sinceTyping < typingGrace && typingWait < maxTypingWait { return nil }
            return .breakDue(long: longBreaks && hadShortBreak && activeSinceLongBreak >= longBreakEvery)
        }
        if !warned && remaining <= warningLead {
            warned = true
            return .warning
        }
        return nil
    }

    /// After sleep, lock or 5+ idle minutes the eyes already rested, so both counters start over.
    mutating func restartFresh() {
        startCycle()
        activeSinceLongBreak = 0
        hadShortBreak = false
    }

    mutating func startCycle(length: TimeInterval? = nil) {
        remaining = length ?? interval
        warned = false
        typingWait = 0
    }

    mutating func finishBreak(long: Bool) {
        startCycle()
        hadShortBreak = !long
        if long { activeSinceLongBreak = 0 }
    }
}

struct Streak: Equatable {
    var days = 0
    var lastDay: Date?

    /// A day counts once you finish at least one break. Kind on purpose.
    mutating func record(_ date: Date, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: date)
        if let lastDay {
            let gap = calendar.dateComponents([.day], from: lastDay, to: today).day ?? 0
            if gap == 0 { return }
            days = gap == 1 ? days + 1 : 1
        } else {
            days = 1
        }
        lastDay = today
    }

    func current(on date: Date, calendar: Calendar = .current) -> Int {
        guard let lastDay else { return 0 }
        let gap = calendar.dateComponents([.day], from: lastDay, to: calendar.startOfDay(for: date)).day ?? 0
        return gap <= 1 ? days : 0
    }

    static func title(for days: Int) -> String {
        switch days {
        case 14...: String(localized: "Legendary Far-Looker")
        case 3...: String(localized: "Eye Ninja")
        default: String(localized: "Casual Blinker")
        }
    }

    static func load(_ d: UserDefaults = .standard) -> Streak {
        Streak(days: d.integer(forKey: "streakDays"), lastDay: d.object(forKey: "streakLastDay") as? Date)
    }

    func save(_ d: UserDefaults = .standard) {
        d.set(days, forKey: "streakDays")
        d.set(lastDay, forKey: "streakLastDay")
    }
}
