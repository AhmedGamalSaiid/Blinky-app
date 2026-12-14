import AVKit
import ServiceManagement
import SwiftUI
import UserNotifications

struct SettingsView: View {
    let prayers: PrayerReminders
    @AppStorage("workInterval") private var workInterval = 1200.0
    @AppStorage("breakLength") private var breakLength = 20.0
    @AppStorage("sound") private var sound = true
    @AppStorage("warning") private var warning = true
    @AppStorage("longBreaks") private var longBreaks = true
    @AppStorage("streaks") private var streaks = true
    @AppStorage("serious") private var serious = false
    @AppStorage("prayers") private var prayerReminders = false
    @State private var sample = Say.breakTitle(long: false)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 0) {
            Form {
                Section { IntervalPickers() }
                Section {
                    Toggle("Chime at the start and end", isOn: $sound)
                    Toggle("Heads-up 10 seconds before", isOn: $warning)
                    Toggle("Stretch breaks", isOn: $longBreaks)
                    Toggle("Daily streak", isOn: $streaks)
                }
                PrayerSection(prayers: prayers)
                Section {
                    Toggle(isOn: $serious) {
                        Text("Serious mode")
                        Text("No jokes. Handy for meetings and screen shares.")
                    }
                    LaunchAtLoginToggle()
                    LanguagePicker()
                }
            }
            .formStyle(.grouped)
            .frame(width: 400)

            preview
        }
        .frame(height: 480)
        .blinkyLanguage()
        .onChange(of: serious) { sample = Say.breakTitle(long: false) }
        .onChange(of: sound) { if sound { NSSound(named: "ChimeStart")?.play() } }
    }

    /// A live, miniature version of the break screen that follows every setting.
    private var preview: some View {
        VStack(spacing: 14) {
            HStack(spacing: 4) {
                Image(nsImage: MenuBarIcon.image(lid: MenuBarIcon.awake))
                Text("\(Int(workInterval / 60))m")
                    .font(.blinky(12, .medium, design: .default).monospacedDigit())
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(.quaternary, in: Capsule())

            HorizonScene(progress: 0.35, dark: scheme == .dark, rtl: Font.isArabic)
                .frame(height: 140)
                .overlay(alignment: .top) {
                    Text(OverlayView.clock(breakLength, long: false))
                        .font(.blinky(30, .bold).monospacedDigit())
                        .foregroundStyle(Color.ink)
                        .contentTransition(.opacity)
                        .animation(motion(Motion.fast), value: breakLength)
                        .padding(.top, 12)
                }
                .overlay(alignment: .bottomTrailing) {
                    BlinkyView(mood: .lookingAway, size: 96, cap: prayerReminders)
                        .animation(reduceMotion ? .easeInOut(duration: Motion.base) : Motion.pop, value: prayerReminders)
                        .scaleEffect(x: Font.isArabic ? -1 : 1)
                        .offset(y: 6)
                        .padding(.trailing, 14)
                }
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            Text(sample)
                .font(.blinky(13, .semibold))
                .multilineTextAlignment(.center)
                .frame(height: 64, alignment: .top)
                .contentTransition(.opacity)
                .animation(motion(Motion.base), value: sample)

            if !serious {
                Button("Another one") { sample = Say.breakTitle(long: false) }
                    .buttonStyle(.link)
                    .transition(.opacity)
            }

            Spacer()
            if longBreaks {
                Label("Plus a 5-minute stretch every \(Int(BreakClock(interval: max(5, workInterval)).stretchInterval / 60)) minutes.", systemImage: "figure.cooldown")
                    .font(.blinky(10, design: .default))
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
            }
        }
        .animation(motion(Motion.base), value: serious)
        .animation(motion(Motion.fast), value: longBreaks)
        .padding(24)
        .frame(width: 290)
        .frame(maxHeight: .infinity)
        .background(.background.secondary)
    }

    private func motion(_ duration: Double) -> Animation? {
        reduceMotion ? nil : .easeInOut(duration: duration)
    }
}

struct IntervalPickers: View {
    @AppStorage("workInterval") private var workInterval = 1200.0
    @AppStorage("breakLength") private var breakLength = 20.0

    var body: some View {
        Picker("Remind me every", selection: $workInterval) {
            ForEach([15, 20, 25, 30, 45, 60], id: \.self) { m in
                Text(m == 20 ? "20 minutes (20-20-20 rule)" : "\(m) minutes").tag(Double(m * 60))
            }
        }
        Picker("Look away for", selection: $breakLength) {
            ForEach([20, 30, 45, 60], id: \.self) { s in
                Text(s == 20 ? "20 seconds (20-20-20 rule)" : "\(s) seconds").tag(Double(s))
            }
        }
    }
}

struct LaunchAtLoginToggle: View {
    @State private var on = SMAppService.mainApp.status == .enabled

    var body: some View {
        Toggle(isOn: Binding(get: { on }, set: { want in
            do {
                if want { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                NSLog("Blinky: launch at login failed: \(error.localizedDescription)")
            }
            on = SMAppService.mainApp.status == .enabled
        })) {
            Text("Launch at login")
            Text("Blinky promises not to be clingy.")
        }
    }
}

/// Sets the app's own AppleLanguages (what System Settings › Language & Region › Applications does),
/// then relaunches, since the language is read once at launch.
struct LanguagePicker: View {
    @State private var choice = (UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?["AppleLanguages"] as? [String])?.first ?? ""

    var body: some View {
        Picker(selection: Binding(get: { choice }, set: { pick in
            guard pick != choice else { return }
            choice = pick
            if pick.isEmpty { UserDefaults.standard.removeObject(forKey: "AppleLanguages") }
            else { UserDefaults.standard.set([pick], forKey: "AppleLanguages") }
            relaunch()
        })) {
            Text("Same as Mac").tag("")
            Text(verbatim: "English").tag("en")
            Text(verbatim: "العربية").tag("ar")
        } label: {
            Text("Language")
            Text("Blinky restarts to switch.")
        }
    }

    private func relaunch() {
        UserDefaults.standard.synchronize()
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: config) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }
}

// MARK: - Onboarding

struct OnboardingView: View {
    var onFinish: () -> Void
    @State private var page = UserDefaults.standard.integer(forKey: "demoPage")  // demoPage: screenshot hook
    @State private var notifications: UNAuthorizationStatus = .notDetermined
    @State private var forward = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            hero
            Group {
                switch page {
                case 0: welcome
                case 1: rhythm
                default: permissions
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .id(page)
            // SwiftUI mirrors the offset in Arabic.
            .transition(.asymmetric(insertion: .offset(x: reduceMotion ? 0 : forward ? 12 : -12).combined(with: .opacity),
                                    removal: .opacity))

            HStack {
                HStack(spacing: 6) {
                    ForEach(0..<3) { i in
                        Circle().fill(i == page ? Color.accentColor : Color.secondary.opacity(0.3)).frame(width: 7, height: 7)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("Step \(page + 1) of 3")
                Spacer()
                if page > 0 {
                    Button("Back") { turn(-1) }
                }
                Button(page == 2 ? "Get started" : "Next") {
                    if page == 2 { onFinish() } else { turn(1) }
                }
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(20)
        }
        .frame(width: 560, height: 560)
        .blinkyLanguage()
        .task { notifications = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus }
    }

    private func turn(_ step: Int) {
        forward = step > 0
        withAnimation(.easeInOut(duration: reduceMotion ? Motion.base : 0.25)) { page += step }
    }

    /// One landscape across the pages: the sun moves along and Blinky walks with it (M19).
    private var hero: some View {
        let i = min(max(page, 0), 2)
        let mood: BlinkyView.Mood = [.idle, .lookingAway, .happy][i]
        return HorizonScene(progress: [0.15, 0.4, 0.7][i], dark: scheme == .dark, rtl: Font.isArabic,
                            arc: i > 0, arcDrop: i > 0 ? 240 : 0)
            .animation(reduceMotion ? nil : Motion.outExpo(Motion.panel), value: page)
            .frame(width: 512, height: i == 0 ? 288 : 150)
            .overlay(alignment: .bottomLeading) {
                BlinkyView(mood: mood, size: i == 0 ? 160 : 110)
                    .scaleEffect(x: Font.isArabic ? -1 : 1)
                    .offset(y: 8)
                    .padding(.leading, [176, 60, 300][i])
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: page)
            .padding(.top, 24)
    }

    private var welcome: some View {
        VStack(spacing: 14) {
            Text("Meet Blinky")
                .font(.blinky(30, .bold))
                .padding(.top, 18)
            Text("Every 20 minutes, look at something 20 feet (6 m) away for 20 seconds. Blinky will remind you. Gently. Mostly.")
                .font(.blinky(15))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
            Spacer(minLength: 0)
        }
    }

    private var rhythm: some View {
        VStack(spacing: 12) {
            Text("Pick your rhythm")
                .font(.blinky(26, .bold))
                .padding(.top, 18)
            Text("The defaults follow the 20-20-20 rule. You can change them later in Settings.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
            Form { IntervalPickers() }
                .formStyle(.grouped)
                .frame(width: 460, height: 130)
                .scrollDisabled(true)
            Spacer(minLength: 0)
        }
    }

    private var permissions: some View {
        VStack(spacing: 12) {
            Text("Two small things")
                .font(.blinky(26, .bold))
                .padding(.top, 18)
            Text("Both optional. Blinky works fine without them.")
                .foregroundStyle(.secondary)
            Form {
                LabeledContent {
                    switch notifications {
                    case .authorized, .provisional:
                        Label("Allowed", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                    case .denied: Text("Off in System Settings").foregroundStyle(.secondary)
                    default:
                        Button("Allow") {
                            Task {
                                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])
                                notifications = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                            }
                        }
                    }
                } label: {
                    Text("Notifications")
                    Text("A quiet heads-up instead of interrupting a video, slideshow or call.")
                }
                LaunchAtLoginToggle()
            }
            .formStyle(.grouped)
            .frame(width: 460, height: 150)
            .scrollDisabled(true)
            .animation(reduceMotion ? .easeInOut(duration: Motion.base) : Motion.outBack(Motion.snappy), value: notifications)
            Spacer(minLength: 0)
        }
    }
}

/// Muted, looping, control-free video. Shows a still frame when Reduce Motion is on.
struct LoopingVideo: NSViewRepresentable {
    let url: URL

    final class Coordinator { var looper: AVPlayerLooper? }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> AVPlayerView {
        let player = AVQueuePlayer()
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        context.coordinator.looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        let view = AVPlayerView()
        view.player = player
        view.controlsStyle = .none
        view.videoGravity = .resizeAspectFill
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            player.seek(to: CMTime(seconds: 2, preferredTimescale: 600))
        } else {
            player.play()
        }
        return view
    }

    func updateNSView(_ nsView: AVPlayerView, context: Context) {}

    static func dismantleNSView(_ nsView: AVPlayerView, coordinator: Coordinator) {
        nsView.player?.pause()
    }
}
