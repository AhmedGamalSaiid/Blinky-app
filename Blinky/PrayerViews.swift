import Adhan
import SwiftUI
import UserNotifications

/// The whole prayer part of Settings. One toggle until it's on.
struct PrayerSection: View {
    let prayers: PrayerReminders
    @AppStorage("prayers") private var on = false
    @AppStorage("prayerMethod") private var method = ""
    @AppStorage("prayerHanafi") private var hanafi = false
    @State private var typing = false
    @State private var notificationsOff = false

    var body: some View {
        Section {
            Toggle(isOn: $on) {
                Text("Prayer reminders")
                Text("A notification at the start of each prayer, a check-in, and one before its time ends.")
            }
            if on {
                if notificationsOff {
                    LabeledContent {
                        SystemSettingsLink(pane: "com.apple.Notifications-Settings.extension")
                    } label: {
                        Label("Notifications are off, so reminders can't appear.", systemImage: "exclamationmark.triangle.fill")
                    }
                }
                place
                if prayers.settings != nil { options }
            }
        }
        // Coming back from System Settings makes the app active again.
        .task(id: on) { await checkNotifications(ask: true) }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await checkNotifications(ask: false) }
            if on && prayers.placeStatus == .denied { prayers.locate() }  // they may have just allowed it
        }
        if on && prayers.settings != nil { times }
    }

    private func checkNotifications(ask: Bool) async {
        guard on else { return }
        let center = UNUserNotificationCenter.current()
        // Before asking too: the request waits for an answer, and its banner is easy to miss.
        notificationsOff = await center.notificationSettings().authorizationStatus != .authorized
        guard ask else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        notificationsOff = await center.notificationSettings().authorizationStatus != .authorized
    }

    // MARK: Location

    @ViewBuilder private var place: some View {
        let known = prayers.settings != nil
        LabeledContent {
            if prayers.placeStatus == .locating {
                ProgressView().controlSize(.small)
            } else if prayers.placeStatus == .denied {
                SystemSettingsLink(pane: "com.apple.settings.PrivacySecurity.extension?Privacy_LocationServices")
            } else {
                Button(known ? "Update location" : "Use my location") { prayers.locate() }
            }
        } label: {
            Text("Location")
            switch prayers.placeStatus {
            case .locating: Text("Finding your approximate location…")
            case .denied: Text("Blinky isn't allowed to use your location. Allow it in System Settings, or enter it yourself.")
            case .failed: Text("Couldn't find your location. Try again, or enter it yourself.")
            case .idle:
                if !known {
                    Text("Prayer times depend on where you are. Blinky asks macOS once for your approximate location, keeps it only on this Mac, and never sends it anywhere.")
                } else if prayers.timeZoneMoved {
                    Text("Your time zone changed. If you've travelled, update your location.")
                } else {
                    Text("Saved on this Mac, to within about 11 km.")
                }
            }
        }
        if typing {
            PlaceFields(settings: prayers.settings) { latitude, longitude in
                prayers.setPlace(latitude: latitude, longitude: longitude)
                typing = false
            }
        } else {
            Button("Enter location yourself") { typing = true }.buttonStyle(.link)
        }
    }

    // MARK: Calculation

    @ViewBuilder private var options: some View {
        Picker("Method", selection: $method) {
            Text("Automatic: \(Self.name(Prefs.regionMethod))").tag("")
            ForEach(PrayerTimetable.methods, id: \.rawValue) { Text(Self.name($0)).tag($0.rawValue) }
        }
        Picker("Asr begins", selection: $hanafi) {
            Text("Standard (Shafi'i, Maliki, Hanbali)").tag(false)
            Text("Later (Hanafi)").tag(true)
        }
    }

    private static func name(_ method: CalculationMethod) -> String {
        switch method {
        case .egyptian: String(localized: "Egyptian Survey Authority")
        case .ummAlQura: String(localized: "Umm al-Qura, Makkah")
        case .dubai: String(localized: "UAE")
        case .kuwait: String(localized: "Kuwait")
        case .qatar: String(localized: "Qatar")
        case .karachi: String(localized: "Karachi")
        case .singapore: String(localized: "Singapore, Malaysia, Indonesia")
        case .turkey: String(localized: "Turkey (approximate)")
        case .moonsightingCommittee: String(localized: "Moonsighting Committee")
        case .northAmerica: String(localized: "North America (ISNA)")
        default: String(localized: "Muslim World League")
        }
    }

    // MARK: Today

    private var times: some View {
        Section {
            let today = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: Date())
            let windows = prayers.clock.windows.filter { $0.day == today }
            if windows.isEmpty {
                Text("Prayer times can't be calculated reliably for this place and date.")
                    .foregroundStyle(.secondary)
                // The adjustments themselves can be the cause, and their steppers are hidden with the times.
                if prayers.settings?.adjustments.values.contains(where: { $0 != 0 }) == true {
                    Button("Reset adjustments") {
                        for prayer in Prayer.allCases { UserDefaults.standard.removeObject(forKey: "prayerAdjust-\(prayer.rawValue)") }
                    }
                }
            }
            ForEach(windows, id: \.key) { PrayerRow(window: $0) }
        } header: {
            Text("Today")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Use the arrows to match your mosque, up to 30 minutes either way.")
                if let latitude = prayers.settings?.latitude, abs(latitude) > 48 {
                    Text("This far from the equator, Fajr and Isha are estimates for part of the year.")
                }
            }
            .font(.blinky(11, design: .default))
            .foregroundStyle(.secondary)
        }
    }
}

private struct PrayerRow: View {
    let window: PrayerWindow
    @AppStorage private var minutes: Int

    init(window: PrayerWindow) {
        self.window = window
        _minutes = AppStorage(wrappedValue: 0, "prayerAdjust-\(window.prayer.rawValue)")
    }

    var body: some View {
        let name = Messages.Prayers.name(window)
        LabeledContent(name) {
            HStack(spacing: 8) {
                if minutes != 0 {
                    Text("\(minutes, format: .number.sign(strategy: .always())) min").foregroundStyle(.secondary)
                }
                Text(Messages.Prayers.time(window.start)).monospacedDigit()
                Stepper("Adjust \(name)", value: $minutes, in: -30...30)
                    .labelsHidden()
                    .accessibilityValue("\(minutes) minutes")
            }
        }
    }
}

struct PlaceFields: View {
    // Text, not numbers: a number field only updates on Return, which would leave Save disabled while typing.
    @State private var latitude: String
    @State private var longitude: String
    let save: (Double, Double) -> Void

    init(settings: PrayerSettings?, save: @escaping (Double, Double) -> Void) {
        _latitude = State(initialValue: settings.map { "\($0.latitude)" } ?? "")
        _longitude = State(initialValue: settings.map { "\($0.longitude)" } ?? "")
        self.save = save
    }

    var body: some View {
        let place = Self.place(latitude, longitude)
        TextField("Latitude", text: $latitude, prompt: Text(verbatim: "30.0"))
        TextField("Longitude", text: $longitude, prompt: Text(verbatim: "31.2"))
        LabeledContent {
            Button("Save") { if let place { save(place.0, place.1) } }
                .disabled(place == nil)
        } label: {
            Text("South and west are negative.").foregroundStyle(.secondary)
        }
    }

    static func place(_ latitude: String, _ longitude: String) -> (Double, Double)? {
        // "30.5", "30,5" or "٣٠٫٥". Not a number format: those ignore what they can't read, such as the S in "33.9S".
        func number(_ s: String) -> Double? {
            Double(s.trimmingCharacters(in: .whitespaces).map { c in
                c == "," || c == "٫" ? "." : c == "−" ? "-" : c.wholeNumberValue.map(String.init) ?? String(c)
            }.joined())
        }
        guard let x = number(latitude), let y = number(longitude), abs(x) <= 90, abs(y) <= 180 else { return nil }
        return (x, y)
    }
}

private struct SystemSettingsLink: View {
    let pane: String
    var body: some View {
        Button("Open System Settings") {
            if let url = URL(string: "x-apple.systempreferences:" + pane) { NSWorkspace.shared.open(url) }
        }
    }
}

/// Opened by clicking a check-in or last call, in case macOS hid its buttons.
struct PrayerQuestionView: View {
    let window: PrayerWindow
    let answer: (Bool) -> Void

    var body: some View {
        VStack(spacing: 16) {
            PrayerSceneView(scene: PrayerScene(.checkIn, window))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.bottom, 4)
            Text(Messages.Prayers.question(window)).font(.blinky(20, .bold))
            Text(Messages.Prayers.ends(window)).foregroundStyle(.secondary)
            HStack {
                Button(Messages.Prayers.notYet) { answer(false) }.keyboardShortcut(.cancelAction)
                Button(Messages.Prayers.yes) { answer(true) }.keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding(20)
        .blinkyLanguage()
    }
}
