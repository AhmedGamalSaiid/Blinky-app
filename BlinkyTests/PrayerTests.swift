import Foundation
import Testing
@testable import Blinky

private let cairoZone = TimeZone(identifier: "Africa/Cairo")!
private let cairo = PrayerSettings(latitude: 30.0, longitude: 31.2, method: .egyptian)

private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int, _ zone: TimeZone = cairoZone) -> Date {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = zone
    return c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}

private func window(_ prayer: Prayer, _ windows: [PrayerWindow], day: Int) -> PrayerWindow {
    windows.first { $0.prayer == prayer && $0.day.day == day }!
}

struct PrayerClockTests {
    let noon = Date(timeIntervalSince1970: 1_800_000_000)

    func clock(_ prayer: Prayer = .dhuhr, minutes: Double = 180, friday: Bool = false, records: [PrayerClock.Record] = []) -> PrayerClock {
        var c = PrayerClock(records: records)
        c.windows = [PrayerWindow(prayer: prayer, day: DateComponents(year: 2027, month: 1, day: 15), isFriday: friday,
                                  start: noon, end: noon + minutes * 60)]
        return c
    }

    /// Ticks once a second from one minute to another and lists what was shown, and at which minute.
    func run(_ c: inout PrayerClock, from: Int = -5, to: Int = 200) -> [String] {
        var shown: [String] = []
        for s in (from * 60)...(to * 60) {
            let now = noon + Double(s)
            _ = c.expire(at: now)
            if let due = c.due(at: now) {
                c.markShown(due.step, for: due.window)
                shown.append("\(due.step)@\(s / 60)")
            }
        }
        return shown
    }

    @Test func eachReminderShowsOnceAtItsTimeThenStops() {
        var c = clock()
        #expect(run(&c) == ["adhan@0", "checkIn@30", "lastCall@160"])  // no answer, or "Not yet": same path
        #expect(c.expire(at: noon + 200 * 60).isEmpty)  // an ended window is reported only once
        c.windows = PrayerTimetable.windows(around: at(2027, 1, 20, 12, 0), settings: cairo, timeZone: cairoZone)
        _ = c.expire(at: at(2027, 1, 20, 12, 0))
        #expect(c.records.isEmpty)  // and forgotten once the timetable moves on
    }

    @Test func cardWaitsForACallAndShowsOnlyTheLatestThatStillFits() {
        var c = clock()
        let w = c.windows[0]
        #expect(c.releaseCard(at: noon) == nil)
        c.holdCard(.adhan, for: w)
        c.holdCard(.checkIn, for: w)
        #expect(c.releaseCard(at: noon + 45 * 60)?.step == .checkIn)
        #expect(!c.hasHeldCard)  // once

        c.holdCard(.adhan, for: w)
        #expect(c.releaseCard(at: w.end) == nil)  // the call outlasted the prayer's time
        c.holdCard(.adhan, for: w)
        c.setPrayed(true, for: w)
        #expect(c.releaseCard(at: noon + 60) == nil)
        c.setPrayed(false, for: w)
        c.holdCard(.checkIn, for: w)
        c.dropCard()  // "Not yet", answered during the call
        #expect(c.releaseCard(at: noon + 60) == nil)
    }

    /// The bug: the check-in's card came and went at an empty desk, and was never shown again.
    @Test func cardWaitsForSomeoneToBeThere() {
        var c = clock()
        c.holdCard(.checkIn, for: c.windows[0])
        #expect(c.releaseCard(at: noon + 30 * 60, idle: 60) == nil)
        #expect(c.hasHeldCard)
        #expect(c.releaseCard(at: noon + 34 * 60, idle: 1)?.step == .checkIn)
        #expect(!c.hasHeldCard)
    }

    @Test func cardCutShortByABreakComesBackUnlessAnswered() {
        var c = clock()
        let w = c.windows[0]
        c.holdCard(.checkIn, for: w)
        _ = c.releaseCard(at: noon + 30 * 60)
        c.reholdCard()
        #expect(c.releaseCard(at: noon + 31 * 60)?.step == .checkIn)
        c.reholdCard()
        c.setPrayed(true, for: w)
        #expect(c.releaseCard(at: noon + 32 * 60) == nil)
        c.setPrayed(false, for: w)
        c.dropCard()  // "Not yet"
        c.reholdCard()
        #expect(!c.hasHeldCard)
    }

    @Test func maghribAndFridayHaveTheirOwnCheckIn() {
        var maghrib = clock(.maghrib, minutes: 80)
        #expect(run(&maghrib) == ["adhan@0", "checkIn@20", "lastCall@60"])
        var friday = clock(friday: true)
        #expect(run(&friday) == ["adhan@0", "checkIn@60", "lastCall@160"])
    }

    @Test func prayedEndsEverythingAtAnyStep() {
        for minute in [5, 31, 161] {
            var c = clock()
            _ = run(&c, to: minute)
            c.setPrayed(true, for: c.windows[0])
            #expect(run(&c, from: minute).isEmpty)
        }
    }

    @Test func undoBringsBackOnlyTheLastCall() {
        var c = clock()
        _ = run(&c, to: 5)
        c.setPrayed(true, for: c.windows[0])
        #expect(run(&c, from: 5, to: 40).isEmpty)
        c.setPrayed(false, for: c.windows[0])
        #expect(run(&c, from: 40) == ["lastCall@160"])
    }

    @Test func wakingMidWindowShowsOnlyWhatFitsNow() {
        for (minute, expected) in [(3, ["adhan@3", "checkIn@30", "lastCall@160"]),  // just after the adhan
                                   (15, ["checkIn@30", "lastCall@160"]),            // before the check-in: wait
                                   (70, ["checkIn@70", "lastCall@160"]),
                                   (155, ["lastCall@160"]),                         // too close to the last call to ask
                                   (170, ["lastCall@170"]),
                                   (180, [])] {
            var c = clock()
            #expect(run(&c, from: minute) == expected, "from minute \(minute)")
        }
        #expect(clock().windows[0].minutesLeft(at: noon + 170 * 60) == 10)  // the real minutes, not 20
    }

    @Test func relaunchNeverRepeats() throws {
        var c = clock()
        _ = run(&c, to: 35)
        let saved = try JSONDecoder().decode([PrayerClock.Record].self, from: JSONEncoder().encode(c.records))
        var relaunched = clock(records: saved)
        #expect(run(&relaunched, from: 36) == ["lastCall@160"])
    }

    @Test func movingAsrLaterKeepsDhuhrPrayedAndDoesNotRepeatAsr() {
        func windows(asr: Double) -> [PrayerWindow] {
            let day = DateComponents(year: 2027, month: 1, day: 15)
            return [PrayerWindow(prayer: .dhuhr, day: day, isFriday: false, start: noon, end: noon + asr * 60),
                    PrayerWindow(prayer: .asr, day: day, isFriday: false, start: noon + asr * 60, end: noon + 400 * 60)]
        }
        var c = PrayerClock()
        c.windows = windows(asr: 180)
        c.setPrayed(true, for: c.windows[0])
        #expect(run(&c, from: 175, to: 182) == ["adhan@180"])
        c.windows = windows(asr: 185)
        #expect(run(&c, from: 182, to: 190).isEmpty)
    }

    @Test func shortWindowsSkipTheCheckIn() {
        var c = clock(.fajr, minutes: 55)
        #expect(run(&c) == ["adhan@0", "lastCall@35"])
        var tiny = clock(.fajr, minutes: 19)
        #expect(run(&tiny) == ["lastCall@0"])
    }
}

struct PrayerTimetableTests {
    /// Published times minus ours, in minutes: fajr, sunrise, dhuhr, asr, maghrib, isha.
    func differences(_ y: Int, _ m: Int, _ d: Int, _ zone: String, _ settings: PrayerSettings, _ published: [(Int, Int)]) -> [Int] {
        let tz = TimeZone(identifier: zone)!
        let w = PrayerTimetable.windows(around: at(y, m, d, 12, 0, tz), settings: settings, timeZone: tz)
        guard !w.isEmpty else { return [999] }
        let ours = [window(.fajr, w, day: d).start, window(.fajr, w, day: d).end] + [.dhuhr, .asr, .maghrib, .isha].map { window($0, w, day: d).start }
        return zip(ours, published).map { Int($0.timeIntervalSince(at(y, m, d, $1.0, $1.1, tz)) / 60) }
    }

    @Test func cairoMatchesTheEgyptianSurveyAuthority() {
        let winter = differences(2026, 1, 15, "Africa/Cairo", cairo, [(5, 20), (6, 52), (12, 4), (14, 58), (17, 17), (18, 39)])
        let summer = differences(2026, 7, 15, "Africa/Cairo", cairo, [(4, 21), (6, 4), (13, 1), (16, 37), (19, 58), (21, 29)])
        #expect((winter + summer).allSatisfy { abs($0) <= 2 }, "\(winter) \(summer)")
    }

    @Test func makkahMatchesUmmAlQura() {
        let s = PrayerSettings(latitude: 21.4, longitude: 39.8, method: .ummAlQura)
        let winter = differences(2016, 1, 5, "Asia/Riyadh", s, [(5, 39), (6, 59), (12, 26), (15, 32), (17, 53), (19, 23)])
        // 8 July 2016 was 3 Shawwal, so Isha is 90 minutes after Maghrib again.
        let summer = differences(2016, 7, 8, "Asia/Riyadh", s, [(4, 18), (5, 44), (12, 26), (15, 43), (19, 7), (20, 37)])
        #expect((winter + summer).allSatisfy { abs($0) <= 2 }, "\(winter) \(summer)")
    }

    /// The mosque's Fajr and Isha use its own twilight estimate, so only those two get more room.
    @Test func londonMatchesAMosqueTimetable() {
        let s = PrayerSettings(latitude: 51.5, longitude: -0.1, method: .moonsightingCommittee, hanafiAsr: true)
        let winter = differences(2026, 1, 15, "Europe/London", s, [(6, 20), (7, 57), (12, 15), (14, 35), (16, 24), (18, 1)])
        let summer = differences(2026, 6, 15, "Europe/London", s, [(2, 39), (4, 40), (13, 6), (18, 39), (21, 23), (22, 44)])
        for d in [winter, summer] {
            #expect(d[1...4].allSatisfy { abs($0) <= 3 }, "\(d)")
            #expect(abs(d[0]) <= 7 && abs(d[5]) <= 11, "\(d)")
        }
    }

    @Test func ramadanMovesIshaAtUmmAlQuraOnly() {
        let riyadh = TimeZone(identifier: "Asia/Riyadh")!
        func gap(_ method: PrayerSettings, _ m: Int, _ d: Int) -> Double {
            let w = PrayerTimetable.windows(around: at(2026, m, d, 12, 0, riyadh), settings: method, timeZone: riyadh)
            return window(.isha, w, day: d).start.timeIntervalSince(window(.maghrib, w, day: d).start) / 60
        }
        let makkah = PrayerSettings(latitude: 21.4, longitude: 39.8, method: .ummAlQura)
        #expect(gap(makkah, 3, 1) == 120)  // Ramadan 1447
        #expect(gap(makkah, 5, 1) == 90)

        // Maghrib ends when twilight does, so Ramadan's extra 30 minutes only delay Isha's adhan.
        func maghribLength(_ m: Int, _ d: Int) -> Double {
            let w = PrayerTimetable.windows(around: at(2026, m, d, 12, 0, riyadh), settings: makkah, timeZone: riyadh)
            let maghrib = window(.maghrib, w, day: d)
            return maghrib.end.timeIntervalSince(maghrib.start) / 60
        }
        #expect(maghribLength(3, 1) == 90 && maghribLength(5, 1) == 90)
    }

    @Test func asrEndsAtTheRealSunset() {
        let istanbul = TimeZone(identifier: "Europe/Istanbul")!
        let s = PrayerSettings(latitude: 41.0, longitude: 29.0, method: .turkey)
        let w = PrayerTimetable.windows(around: at(2026, 6, 21, 12, 0, istanbul), settings: s, timeZone: istanbul)
        #expect(window(.maghrib, w, day: 21).start.timeIntervalSince(window(.asr, w, day: 21).end) == 7 * 60)
    }

    @Test func ishaEndsAtTheNextFajr() {
        let w = PrayerTimetable.windows(around: at(2026, 7, 15, 12, 0), settings: cairo, timeZone: cairoZone)
        #expect(window(.isha, w, day: 15).end == window(.fajr, w, day: 16).start)
        var c = PrayerClock()
        c.windows = w
        #expect(c.current(at: at(2026, 7, 16, 3, 0))?.prayer == .isha)
    }

    @Test func ishaPastMidnightBelongsToTheDayItStarted() {
        // Cairo, 15 July 2026: Isha runs on past 12:00 AM.
        let now = at(2026, 7, 16, 0, 5)
        var c = PrayerClock()
        c.windows = PrayerTimetable.windows(around: now, settings: cairo, timeZone: cairoZone)
        let isha = c.current(at: now)
        #expect(isha?.prayer == .isha && isha?.day.day == 15)
        // Marked before midnight, recalculated after it: still prayed.
        var before = PrayerClock()
        before.windows = PrayerTimetable.windows(around: at(2026, 7, 15, 23, 0), settings: cairo, timeZone: cairoZone)
        before.setPrayed(true, for: before.current(at: at(2026, 7, 15, 23, 0))!)
        before.windows = c.windows
        #expect(before.expire(at: now).isEmpty && before.due(at: now) == nil)
    }

    @Test func clockChangesKeepTheRealTimes() {
        // Egypt moved its clocks forward at midnight on Friday 24 April 2026.
        let w = PrayerTimetable.windows(around: at(2026, 4, 24, 12, 0), settings: cairo, timeZone: cairoZone)
        let gap = window(.dhuhr, w, day: 24).start.timeIntervalSince(window(.dhuhr, w, day: 23).start)
        #expect(abs(gap - 86_400) <= 60)
        #expect(w.count == 15 && Set(w.map(\.key)).count == 15)
    }

    @Test func anotherTimeZoneDoesNotMoveTheMoment() {
        let now = at(2026, 7, 15, 13, 30)
        for zone in ["Africa/Cairo", "Europe/London", "Asia/Tokyo", "America/Los_Angeles"] {
            var c = PrayerClock()
            c.windows = PrayerTimetable.windows(around: now, settings: cairo, timeZone: TimeZone(identifier: zone)!)
            #expect(c.current(at: now)?.key == "2026-7-15-dhuhr", "\(zone)")
        }
    }

    @Test func onlyFridayDhuhrIsJumuah() {
        let w = PrayerTimetable.windows(around: at(2026, 12, 11, 12, 0), settings: cairo, timeZone: cairoZone)  // a Friday
        #expect(w.filter(\.isJumuah).map(\.key) == ["2026-12-11-dhuhr"])
    }

    @Test func adjustmentsMoveOnePrayer() {
        var s = cairo
        s.adjustments = [.asr: 5]
        let now = at(2026, 1, 15, 12, 0)
        let plain = PrayerTimetable.windows(around: now, settings: cairo, timeZone: cairoZone)
        let moved = PrayerTimetable.windows(around: now, settings: s, timeZone: cairoZone)
        #expect(window(.asr, moved, day: 15).start.timeIntervalSince(window(.asr, plain, day: 15).start) == 300)
        #expect(window(.dhuhr, moved, day: 15).start == window(.dhuhr, plain, day: 15).start)
    }

    /// Tromsø has no sunrise in December and no sunset in June. No times is better than wrong ones.
    @Test func showsNothingWhereTimesCannotBeTrusted() {
        let oslo = TimeZone(identifier: "Europe/Oslo")!
        let tromso = PrayerSettings(latitude: 69.6, longitude: 19.0, method: .muslimWorldLeague)
        for month in [6, 12] {
            #expect(PrayerTimetable.windows(around: at(2026, month, 21, 12, 0, oslo), settings: tromso, timeZone: oslo).isEmpty)
        }
        for day in 0..<365 {
            let w = PrayerTimetable.windows(around: at(2026, 1, 1, 12, 0, oslo) + Double(day) * 86_400, settings: tromso, timeZone: oslo)
            #expect(w.allSatisfy { $0.start < $0.end && $0.end.timeIntervalSince($0.start) < 86_400 })
        }
    }
}

struct PlaceFieldsTests {
    @Test func readsWholeNumbersOnly() {
        for latitude in ["30.5", "30,5", "٣٠٫٥", " 30.5 "] { #expect(PlaceFields.place(latitude, "31.2")?.0 == 30.5, "\(latitude)") }
        #expect(PlaceFields.place("-33.9", "−18.4")?.1 == -18.4)
        for bad in ["33.9S", "30.5N", "", "91", "1,234.5"] { #expect(PlaceFields.place(bad, "0") == nil, "\(bad)") }
    }
}

struct PrayerCopyTests {
    private func sample(_ prayer: Prayer, friday: Bool = false) -> PrayerWindow {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        return PrayerWindow(prayer: prayer, day: DateComponents(year: 2027, month: 1, day: 15), isFriday: friday, start: start, end: start + 7200)
    }

    @Test func everyPrayerSaysItsTimeIsOver() {
        for prayer in Prayer.allCases {
            let w = sample(prayer)
            let (title, body) = Messages.Prayers.notification(.lastCall, w, at: w.end - 12 * 60 - 5)
            #expect(body.contains("About 12 minutes left"))
            #expect(body.contains("time is over") && !body.contains("preferred time"))
            #expect(!title.contains("preferred time"))
            #expect(title.contains(Messages.Prayers.time(w.end)))
        }
        #expect(Messages.Prayers.lastCall(sample(.asr), at: sample(.asr).end - 70).contains("About 1 minute left"))
        #expect(Messages.Prayers.question(sample(.dhuhr, friday: true)) == "Have you prayed Jumu'ah?")
    }

    @Test func nextPrayerSaysHowLongIsLeft() throws {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        func left(_ seconds: Double, _ locale: String) -> String {
            Messages.Prayers.timeLeft(until: start, at: start - seconds, locale: Locale(identifier: locale))
        }
        #expect(left(72 * 60, "en_US") == "1 hour, 12 minutes")
        #expect(left(59 * 60 + 1, "en_US") == "1 hour")  // rounded up
        #expect(left(3, "en_US") == "1 minute")
        #expect(left(125 * 60, "ar@numbers=latn") == "ساعتان و5 دقائق")
        #expect(Messages.Prayers.next(sample(.asr), at: start - 45 * 60).hasSuffix("(45 minutes left)"))
        let ar = try #require(Bundle.main.path(forResource: "ar", ofType: "lproj").flatMap(Bundle.init(path:)))
        let line = String(format: ar.localizedString(forKey: "Next: %@ at %@ (%@ left)", value: nil, table: nil), "العصر", "2:47 م", "45 دقيقة")
        #expect(line == "الصلاة القادمة: العصر الساعة 2:47 م (متبقي 45 دقيقة)")
    }

    @Test func defaultMethodFollowsTheRegion() {
        #expect(PrayerTimetable.defaultMethod(region: "EG") == .egyptian)
        #expect(PrayerTimetable.defaultMethod(region: "GB") == .moonsightingCommittee)
        #expect(PrayerTimetable.defaultMethod(region: nil) == .muslimWorldLeague)
        #expect(!PrayerTimetable.methods.contains(.tehran))
    }
}

extension PrayerCopyTests {
    /// The Arabic plurals are nested, which is easy to break, so check what a reader sees.
    @Test func arabicLastCallReadsCorrectly() throws {
        let ar = try #require(Bundle.main.path(forResource: "ar", ofType: "lproj").flatMap(Bundle.init(path:)))
        func line(_ key: String, _ args: any CVarArg...) -> String {
            String(format: ar.localizedString(forKey: key, value: nil, table: nil), locale: Locale(identifier: "ar@numbers=latn"), arguments: args)
                .filter { $0 != "\u{2068}" && $0 != "\u{2069}" }  // invisible marks Foundation puts around inserted names
        }
        let key = "About %lld minutes left for %@. After that, its time is over."
        #expect(line(key, 20, "الظهر") == "يتبقى نحو 20 دقيقة على انتهاء وقت صلاة الظهر، وبعدها يخرج وقتها.")
        #expect(line(key, 5, "الفجر") == "يتبقى نحو 5 دقائق على انتهاء وقت صلاة الفجر، وبعدها يخرج وقتها.")
        #expect(line(key, 2, "العشاء") == "يتبقى نحو دقيقتين على انتهاء وقت صلاة العشاء، وبعدها يخرج وقتها.")
        #expect(line("All set. No more reminders for %@.", "الظهر") == "تمّ. لا مزيد من التذكيرات بصلاة الظهر.")
        #expect(line("That's okay. %@", "ينتهي وقت صلاة الظهر الساعة 2:38 م.") == "لا بأس. ينتهي وقت صلاة الظهر الساعة 2:38 م.")
    }
}

@MainActor struct PrayerSceneTests {
    private func window(_ prayer: Prayer, _ y: Int, _ m: Int, _ d: Int, friday: Bool = false) -> PrayerWindow {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        return PrayerWindow(prayer: prayer, day: DateComponents(year: y, month: m, day: d), isFriday: friday, start: start, end: start + 7200)
    }

    @Test func eachStepHasItsSceneAndOnlyJumuahIsLarger() {
        for prayer in Prayer.allCases {
            let w = window(prayer, 2026, 12, 18, friday: true)
            #expect(PrayerScene(step: .adhan, w).kind == .adhan)
            #expect(PrayerScene(step: .checkIn, w).kind == .checkIn)
            #expect(PrayerScene(step: .lastCall, w).kind == .lastCall)
            #expect(PrayerScene(.prayed, w).prayer == prayer)
            #expect(PrayerScene(.prayed, w).isJumuah == (prayer == .dhuhr))
        }
    }

    /// Ramadan 1448 starts on 8 February 2027, so its first night is the evening of the 7th. Eid is on 9 March.
    @Test func ramadanStartsAndEndsAtSunset() {
        func lantern(_ prayer: Prayer, _ m: Int, _ d: Int) -> Bool { PrayerScene(.adhan, window(prayer, 2027, m, d)).isRamadan }
        #expect(!lantern(.asr, 2, 7))
        #expect(lantern(.maghrib, 2, 7))
        #expect(lantern(.fajr, 2, 8))
        let eve = (1...12).first { !lantern(.maghrib, 3, $0) }!  // the evening before Eid
        #expect(lantern(.asr, 3, eve) && !lantern(.isha, 3, eve) && !lantern(.fajr, 3, eve + 1))
    }

    @Test func theSunOnlySinksAndHidesAtFajrAndMaghrib() {
        for prayer in Prayer.allCases {
            let suns = [PrayerScene.Kind.adhan, .checkIn, .lastCall].map { PrayerScene($0, window(prayer, 2026, 12, 13)).sun }
            if prayer == .fajr || prayer == .maghrib {
                #expect(suns == [nil, nil, nil])
            } else {
                #expect(suns.compactMap { $0 }.count == 3 && suns.compactMap { $0 } == suns.compactMap { $0 }.sorted())
            }
        }
    }

    /// Cues run one after another, so one out of order would play late. Answers must fit their 3.5 s card.
    @Test func cuesAreInOrderAndFitTheCard() {
        for kind in PrayerScene.Kind.allCases {
            let times = PrayerSceneView.cues(kind, toMosque: -1).map(\.at)
            #expect(times == times.sorted())
            #expect(times.last! < (kind == .prayed || kind == .notYet ? 3 : 4.5))
        }
    }
}
