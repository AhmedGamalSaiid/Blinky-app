import AVKit
import ServiceManagement
import SwiftUI
import UserNotifications

struct SettingsView: View {
    @AppStorage("workInterval") private var workInterval = 1200.0
    @AppStorage("breakLength") private var breakLength = 20.0
    @AppStorage("sound") private var sound = true
    @AppStorage("warning") private var warning = true
    @AppStorage("longBreaks") private var longBreaks = true
    @AppStorage("streaks") private var streaks = true
    @AppStorage("serious") private var serious = false
    @State private var sample = Say.breakTitle(long: false)

    var body: some View {
        HStack(spacing: 0) {
            Form {
                Section { IntervalPickers() }
                Section {
                    Toggle("Chime at the start and end", isOn: $sound)
                    Toggle("Heads-up 10 seconds before", isOn: $warning)
                    Toggle("Stretch break every 2 hours", isOn: $longBreaks)
                    Toggle("Daily streak", isOn: $streaks)
                }
                Section {
                    Toggle(isOn: $serious) {
                        Text("Serious mode")
                        Text("No jokes. Handy for meetings and screen shares.")
                    }
                    LaunchAtLoginToggle()
                }
            }
            .formStyle(.grouped)
            .frame(width: 400)

            preview
        }
        .frame(height: 480)
        .font(Font.arabicBody)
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

            ZStack {
                CountdownRing(progress: 0.35, lineWidth: 6)
                BlinkyView(mood: .lookingAway, size: 96)
            }
            .frame(width: 140, height: 140)
            .padding(.top, 8)

            Text(OverlayView.clock(breakLength, long: false))
                .font(.blinky(24, .semibold).monospacedDigit())
                .foregroundStyle(.secondary)

            Text(sample)
                .font(.blinky(13, .semibold))
                .multilineTextAlignment(.center)
                .frame(height: 64, alignment: .top)
                .contentTransition(.opacity)

            Button("Another one") {
                withAnimation { sample = Say.breakTitle(long: false) }
            }
            .buttonStyle(.link)
            .opacity(serious ? 0 : 1)

            Spacer()
            if longBreaks {
                Label("Plus a 5-minute stretch every 2 hours.", systemImage: "figure.cooldown")
                    .font(.blinky(10, design: .default))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(24)
        .frame(width: 290)
        .frame(maxHeight: .infinity)
        .background(.background.secondary)
    }
}

struct IntervalPickers: View {
    @AppStorage("workInterval") private var workInterval = 1200.0
    @AppStorage("breakLength") private var breakLength = 20.0

    var body: some View {
        Picker("Remind me every", selection: $workInterval) {
            ForEach([15, 20, 25, 30, 45, 60], id: \.self) { m in
                Text(m == 20 ? "20 minutes (recommended)" : "\(m) minutes").tag(Double(m * 60))
            }
        }
        Picker("Look away for", selection: $breakLength) {
            ForEach([20, 30, 45, 60], id: \.self) { s in
                Text(s == 20 ? "20 seconds (recommended)" : "\(s) seconds").tag(Double(s))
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

// MARK: - Onboarding

struct OnboardingView: View {
    var onFinish: () -> Void
    @State private var page = UserDefaults.standard.integer(forKey: "demoPage")  // demoPage: screenshot hook
    @State private var notifications: UNAuthorizationStatus = .notDetermined

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch page {
                case 0: welcome
                case 1: rhythm
                default: permissions
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .id(page)
            .transition(.opacity)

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
                    Button("Back") { withAnimation { page -= 1 } }
                }
                Button(page == 2 ? "Get started" : "Next") {
                    if page == 2 { onFinish() } else { withAnimation { page += 1 } }
                }
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(20)
        }
        .frame(width: 560, height: 560)
        .font(Font.arabicBody)
        .task { notifications = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus }
    }

    private var welcome: some View {
        VStack(spacing: 14) {
            Group {
                if let url = Bundle.main.url(forResource: "onboarding", withExtension: "mp4") {
                    LoopingVideo(url: url).frame(width: 512, height: 288)
                } else {
                    BlinkyView(mood: .happy, size: 200).frame(width: 512, height: 288)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.top, 24)
            Text("Meet Blinky")
                .font(.blinky(30, .bold))
            Text("Every 20 minutes, look at something 20 feet (6 m) away for 20 seconds. Blinky will remind you. Gently. Mostly.")
                .font(.blinky(15))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
        }
    }

    private var rhythm: some View {
        VStack(spacing: 12) {
            BlinkyView(mood: .lookingAway, size: 120).padding(.top, 28)
            Text("Pick your rhythm")
                .font(.blinky(26, .bold))
            Text("The defaults follow the 20-20-20 rule. You can change them later in Settings.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
            Form { IntervalPickers() }
                .formStyle(.grouped)
                .frame(width: 460, height: 130)
                .scrollDisabled(true)
        }
    }

    private var permissions: some View {
        VStack(spacing: 12) {
            BlinkyView(mood: .happy, size: 120).padding(.top, 28)
            Text("Two small things")
                .font(.blinky(26, .bold))
            Text("Both optional. Blinky works fine without them.")
                .foregroundStyle(.secondary)
            Form {
                LabeledContent {
                    switch notifications {
                    case .authorized, .provisional: Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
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
