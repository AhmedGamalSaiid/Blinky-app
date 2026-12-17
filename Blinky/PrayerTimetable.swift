import Adhan
import Foundation

/// Everything the times depend on besides the date. Equatable, so the day's times are only recalculated when one changes.
struct PrayerSettings: Equatable {
    var latitude, longitude: Double
    var method: CalculationMethod
    var hanafiAsr = false
    var adjustments: [Prayer: Int] = [:]  // minutes
}

enum PrayerTimetable {
    /// Tehran is left out: it follows Ja'fari windows, which we haven't researched.
    static let methods: [CalculationMethod] = [
        .egyptian, .ummAlQura, .dubai, .kuwait, .qatar, .karachi, .singapore, .turkey,
        .moonsightingCommittee, .northAmerica, .muslimWorldLeague,
    ]

    static func defaultMethod(region: String?) -> CalculationMethod {
        switch region {
        case "EG": .egyptian
        case "SA": .ummAlQura
        case "AE": .dubai
        case "KW": .kuwait
        case "QA": .qatar
        case "PK", "IN", "BD", "AF": .karachi
        case "SG", "MY", "ID", "BN": .singapore
        case "TR": .turkey
        case "GB", "IE", "US", "CA": .moonsightingCommittee
        default: .muslimWorldLeague
        }
    }

    /// Yesterday's, today's and tomorrow's windows in order, or none at all if any can't be trusted:
    /// near the poles the sun may not rise or set, and the library then returns nothing or times out of order.
    static func windows(around now: Date, settings: PrayerSettings, timeZone: TimeZone = .current) -> [PrayerWindow] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = calendar.startOfDay(for: now)
        let days = (-1...2).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: today).flatMap { Day($0, calendar, settings) }
        }
        guard days.count == 4 else { return [] }

        var all: [PrayerWindow] = []
        for (day, next) in zip(days, days.dropFirst()) {
            for (prayer, start, end) in [
                (Prayer.fajr, day.fajr, day.sunrise), (.dhuhr, day.dhuhr, day.asr), (.asr, day.asr, day.sunset),
                (.maghrib, day.maghrib, day.twilightEnd), (.isha, day.isha, next.fajr),
            ] {
                all.append(PrayerWindow(prayer: prayer, day: day.date, isFriday: day.isFriday, start: start, end: end))
            }
        }
        let inOrder = all.allSatisfy { $0.start < $0.end } && zip(all, all.dropFirst()).allSatisfy { $0.end <= $1.start }
        return inOrder ? all : []
    }

    private struct Day {
        let date: DateComponents
        let isFriday: Bool
        let fajr, sunrise, dhuhr, asr, sunset, maghrib, twilightEnd, isha: Date

        init?(_ start: Date, _ calendar: Calendar, _ s: PrayerSettings) {
            date = calendar.dateComponents([.year, .month, .day], from: start)
            isFriday = calendar.component(.weekday, from: start) == 6
            let place = Coordinates(latitude: s.latitude, longitude: s.longitude)

            var p = s.method.params
            p.madhab = s.hanafiAsr ? .hanafi : .shafi
            // Not HighLatitudeRule.recommended: in 1.5.0 it ignores the southern hemisphere.
            p.highLatitudeRule = abs(s.latitude) > 48 ? .seventhOfTheNight : .middleOfTheNight
            func minutes(_ prayer: Prayer) -> Int { s.adjustments[prayer] ?? 0 }
            p.adjustments = PrayerAdjustments(fajr: minutes(.fajr), dhuhr: minutes(.dhuhr), asr: minutes(.asr),
                                              maghrib: minutes(.maghrib), isha: minutes(.isha))
            var ramadanDelay = 0
            if s.method == .ummAlQura {
                var hijri = Calendar(identifier: .islamicUmmAlQura)
                hijri.timeZone = calendar.timeZone
                // Umm al-Qura's Isha is 120 minutes after Maghrib in Ramadan instead of 90.
                // Isha belongs to the Islamic day that starts at sunset, so read the month at the next day's noon,
                // as PrayerScene does: the first night of Ramadan gets 120, the eve of Eid 90.
                if hijri.component(.month, from: start + 36 * 3600) == 9 { ramadanDelay = 30 }
            }
            p.adjustments.isha += ramadanDelay
            // Some methods start Maghrib 3 to 7 safety minutes after sunset. Asr ends at the real one.
            let plain = CalculationMethod.muslimWorldLeague.params
            guard let t = PrayerTimes(coordinates: place, date: date, calculationParameters: p),
                  let sun = PrayerTimes(coordinates: place, date: date, calculationParameters: plain) else { return nil }
            (fajr, sunrise, dhuhr, asr, isha) = (t.fajr, t.sunrise, t.dhuhr, t.asr, t.isha)
            maghrib = t.maghrib
            twilightEnd = t.isha - TimeInterval(ramadanDelay * 60)  // twilight doesn't last longer in Ramadan
            sunset = min(sun.maghrib, t.maghrib)
        }
    }
}
