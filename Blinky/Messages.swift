// Everything Blinky says lives in this file. Translations live in Localizable.xcstrings.
// House rules: one line, kind, never guilt-trips, never mocks.

import Foundation

enum Messages {
    private static func localized(_ list: [String.LocalizationValue]) -> [String] { list.map { String(localized: $0) } }

    static let breaks = localized([
        "Your eyes called. They want a vacation. 20 seconds is all they could afford.",
        "Look at something far away. No, your fridge doesn't count… okay, fine, it counts.",
        "Blink! Your eyeballs aren't screensavers.",
        "Find the farthest thing you can see. Wave at it. It's lonely.",
        "Staring contest with the screen: you lost. Look away.",
        "The pixels will wait. They're very patient pixels.",
        "Go find a horizon. Any horizon. A tall plant will do.",
        "Look out the window like you're in a music video.",
        "Gaze into the distance. Look mysterious. You've earned it.",
        "Quick, look at something far away before it gets away.",
        "Nothing exciting happens on screen in the next 20 seconds. Promise.",
        "Time to rest your peepers. Blinky insists.",
        "Let your eyes do absolutely nothing. They're great at it.",
        "Pretend you're a lighthouse keeper. Scan the horizon.",
        "Spot something far away and give it a name. Blinky suggests Gerald.",
        "Close-up mode off. Landscape mode on.",
        "Look far away and think about snacks. Highly recommended.",
        "Your eyes have been working overtime. Union rules: tiny break.",
        "Blink slowly, like a cat who knows things.",
        "That tab isn't going anywhere. Neither is that email.",
        "Stare at the farthest corner of the room like it owes you money.",
        "Distance is healthy in some relationships. Especially with screens.",
        "Eyes up, shoulders down, jaw unclenched. There you go.",
        "Find the most boring far-away thing. Admire it anyway.",
        "Your screen needs a moment alone too.",
        "Look at a tree. Or a building. Or a very distant pigeon.",
        "Plot twist: the best view isn't on your screen.",
        "Blink a few times. Your eyes will throw a tiny party.",
        "Twenty feet, twenty seconds, zero emails.",
        "Zoom out. Literally.",
        "Your focus muscles would like to unclench now, please.",
        "Look far away. Squint dramatically if you like. Blinky won't tell.",
    ])

    static let stretches = localized([
        "Stretch break! Reach for the snacks on the top shelf.",
        "Roll those shoulders. They've been hunched since lunch.",
        "Get up, walk around, refill your water. Blinky will guard the screen.",
        "Reach for the sky. Then your toes. Knees count too.",
        "Slow neck rolls. Blinky has no neck, so do one for Blinky.",
        "Big stretch, big yawn, tiny walk. Go.",
    ])

    /// Picked in order: the more you snooze, the cheekier it gets.
    static let snoozes = localized([
        "Snoozed. Blinky is disappointed but understanding.",
        "Again? Blinky is writing this down.",
        "Snoozed again. Blinky bought a tiny notebook.",
        "Blinky respects the hustle. Your eyes filed a small complaint.",
        "Snoozed. Blinky will just… wait here. Blinking.",
    ])

    static let done = localized([
        "Eyes refreshed. Back to it, champ.",
        "Fresh eyes unlocked.",
        "Nice. Your eyeballs say thanks.",
        "Look at you, taking care of yourself.",
        "Break complete. Blinky is proud of you.",
    ])

    static let warning = String(localized: "Break in 10s… finish that sentence.")
    static let deferred = String(localized: "Blinky didn't want to interrupt. Look away for a moment when you can.")
    static let stillThere = String(localized: "Are you still here?")
    static let stillThereHint = String(localized: "Move the mouse or press any key. Otherwise I'll pause.")
    static let breakReadyHint = String(localized: "Move the mouse or press any key to start your break.")
    static let breakHint = String(localized: "Look at something 20 feet (6 m) away.")
    static let stretchHint = String(localized: "Stand up, stretch, and walk around for a bit.")

    /// Prayer reminders. Same words in every mode: no jokes, no guilt, and no rulings.
    enum Prayers {
        static let yes = String(localized: "Yes, I prayed")
        static let notYet = String(localized: "Not yet")
        static let prayed = String(localized: "I prayed")

        static func name(_ w: PrayerWindow) -> String {
            switch w.prayer {
            case .fajr: String(localized: "Fajr")
            case .dhuhr: w.isJumuah ? String(localized: "Jumu'ah") : String(localized: "Dhuhr")
            case .asr: String(localized: "Asr")
            case .maghrib: String(localized: "Maghrib")
            case .isha: String(localized: "Isha")
            }
        }
        static func time(_ date: Date) -> String {
            date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: .blinky))
        }
        static func next(_ w: PrayerWindow, at now: Date) -> String {
            String(localized: "Next: \(name(w)) at \(time(w.start)) (\(timeLeft(until: w.start, at: now)) left)")
        }
        /// "2 hours, 5 minutes", rounded up so it never says 0.
        static func timeLeft(until date: Date, at now: Date, locale: Locale = .blinky) -> String {
            let minutes = max(1, (date.timeIntervalSince(now) / 60).rounded(.up))
            return Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide).locale(locale))
        }
        static func question(_ w: PrayerWindow) -> String { String(localized: "Have you prayed \(name(w))?") }
        static func ends(_ w: PrayerWindow) -> String {
            String(localized: "\(name(w)) ends at \(time(w.end)).")
        }
        static func settled(_ w: PrayerWindow) -> String { String(localized: "All set. No more reminders for \(name(w)).") }
        static func later(_ w: PrayerWindow) -> String { String(localized: "That's okay. \(ends(w))") }
        static func lastCall(_ w: PrayerWindow, at now: Date) -> String {
            let minutes = w.minutesLeft(at: now)
            return String(localized: "About \(minutes) minutes left for \(name(w)). After that, its time is over.", locale: .blinky)
        }

        static func notification(_ step: PrayerStep, _ w: PrayerWindow, at now: Date) -> (title: String, body: String) {
            switch step {
            case .adhan: (name(w), hint(step, w, at: now))
            case .checkIn: (name(w), question(w))
            case .lastCall: (ends(w), lastCall(w, at: now))
            }
        }
        static func hint(_ step: PrayerStep, _ w: PrayerWindow, at now: Date) -> String {
            switch step {
            case .adhan: String(localized: "It's time for \(name(w)).")
            case .checkIn: question(w)
            case .lastCall: ends(w)
            }
        }
    }

    /// Serious mode: no jokes, same information.
    enum Serious {
        static let breakTitle = String(localized: "Time for an eye break")
        static let stretchTitle = String(localized: "Time for a stretch break")
        static let snooze = String(localized: "Snoozed for 5 minutes.")
        static let done = String(localized: "Break complete.")
        static let warning = String(localized: "Break in 10 seconds.")
        static let deferred = String(localized: "An eye break is due. Look away for 20 seconds when you can.")
    }
}
