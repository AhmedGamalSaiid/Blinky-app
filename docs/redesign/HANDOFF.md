# Blinky redesign: technical handoff for Claude Code

This is the build brief for the Horizon redesign of Blinky. It assumes you have the repo open and nothing else.

Read in this order:

1. This file: what to build, where, and what must not change.
2. [motion-spec.md](motion-spec.md): every motion (M01–M28), with tokens, timings, interruptibility and Reduce Motion.
3. The design canvas "Blinky Redesign" (Claude Design artifact), for pixels. A board index is at the end of this file.

Pick the canvas page you need:

- **Stage C:** final UI in every state.
- **Stage D:** storyboards.
- **Stage E:** a clickable prototype that runs the app's real rules.
- **Stage F:** the motion spec.

## 1. Ground rules

- **Visuals and motion only.** Scheduling, timing, copy, settings and persistence stay exactly as they are. Section 2 lists what must stay identical.
- **No new user-facing strings.** Every text in the design already exists in `Localizable.xcstrings` or `Messages.swift`. If you find yourself adding one, it belongs to an optional proposal (section 9).
- **Optional proposals are off by default.** Anything tagged *Optional proposal* or *New motion* (section 9) is built behind a constant, or left out, until the owner decides.
- **Accessibility comes first.** Motion never delays input or VoiceOver. Every motion has a Reduce Motion path.
- **Render only what is visible.** No per-frame work while no Blinky UI is on screen. Section 7 has the budget.
- **Keep the codebase's shape.** It has 9 Swift files, AppKit controllers and SwiftUI views. Add files only where noted.

## 2. Behaviour that must stay identical

| What | Where today | Value |
|---|---|---|
| Status icon lid steps | `AppModel.updateIcon` (AppModel.swift:244) | `awake 0.22 + floor(progress × 6) × 0.09`; paused = shut eye with lashes |
| Menu bar text | `AppModel.refreshMenuText` | `"\(min)m"`, empty when paused or idle |
| Menu items and order | `StatusMenu.menuNeedsUpdate` (BlinkyApp.swift:49) | status line, streak line, separator, Start break now, Pause ▸ (30 min, 1 h, Until resumed) or Resume, separator, Settings… ⌘,, Quit Blinky ⌘Q |
| Warning | `AppModel.tick` | Peek 10 s before a break, shown **5 s**, only when `Prefs.warning` and not `FocusGuard.shouldDefer()` |
| Snooze | `AppModel.snooze` | 5-minute cycle; reply peek 3.5 s; line chosen by `snoozeCount` |
| Skip / Esc | `AppModel.skip`, `.keyboardShortcut(.cancelAction)` | Unfinished break resets the cycle |
| Break end | `AppModel.finishBreak` | Auto-finish after length; done line; streak recorded; overlay closes after **2.4 s** |
| Overlay fades | `OverlayController.show/hide` | 0.6 s in, 0.6 s out; one `KeyPanel` per screen at `.screenSaver`; key on main screen |
| Peek panel | `PeekController` | Borderless, `.statusBar`, click-through, anchored under the status item, hide 0.4 s, VoiceOver announcement |
| Stretch | `BreakClock` | 300 s at the first break after 1 h active, never twice in a row, when `longBreaks` |
| Focus guard | `FocusGuard` | Defers to a notification instead of the overlay |
| Serious mode | `Messages.Serious` | Copy swap only |
| Arabic | `Typography.swift` | thmanyah sans, Latin digits, mirrored layout |

The existing tests in `BlinkyTests/BlinkyTests.swift` must keep passing unchanged.

## 3. Design summary

The "Horizon" direction treats Blinky as a small living companion in a calm landscape. Each break is a sun travelling a dotted arc over two hills and a tree, and the countdown is the sun's progress. Two ideas carry over from "Pebble":

- **Peek:** the bubble grows out of the menu bar eye.
- **Menu:** stays a native `NSMenu`, with a picture header.

During work nothing moves except the icon's lid. During a break almost nothing moves except the sun.

## 4. Shared pieces to build first

### 4.1 `HorizonScene` (new SwiftUI view, new file `HorizonScene.swift`)

This is one landscape used by the overlay, menu header, settings preview, onboarding and peek strip. The reference is the `Scene.dc.html` board. Its geometry sits in a 1280 × 800 reference space, scaled with `xMidYMax slice`.

| Parameter | Type | Meaning |
|---|---|---|
| `progress` | `Double` 0…1 | Sun position on the arc `M 150 420 Q 640 60 1130 420` |
| `dark` | `Bool` | Night palette: stars, moon-coloured sun |
| `rtl` | `Bool` | Mirror horizontally (Arabic) |
| `wash` | `Bool` | Sky alpha 0.94 / 0.8 / 0.45 top → bottom so the overlay blur shows through |
| `marks` | `Int` | Minute marks on the arc (stretch: 5 → 4 dots) |
| `done` | `Bool` | Sun r 22 → 30, glow r 70 → 120, trail fills the arc |
| `rise` | `Double` 0…1 | Hills offset `(1 − rise) × 170` (far) and `× 230` (near) |
| `sunScale` | `Double` | Sun scale; sun opacity = `min(1, sunScale × 1.5)` |

The scene layers, from back to front:

1. **Sky:** a gradient.
2. **Stars:** dark mode only.
3. **Clouds:** two of them, an 80 s drift (M11).
4. **Dotted arc track:** stroke 3, dash 2/12.
5. **Trail:** opacity 0.55.
6. **Sun with radial glow.**
7. **Far hill:** an ellipse at (640, 1010) with radii 900 × 330, plus a tree at (210, 722).
8. **Near hill:** an ellipse at (1060, 1000) with radii 520 × 250.

Colours:

| Token | Light | Dark |
|---|---|---|
| sky top / bottom | `#9ED1FF` / `#E3F3FF` | `#1B2442` / `#3A4675` |
| sun | `#FFC85C` | `#F2EBD8` |
| arc track | `rgba(41,36,58,.25)` | `rgba(255,255,255,.3)` |
| cloud | `rgba(255,255,255,.8)` | `rgba(255,255,255,.07)` |
| far hill / near hill | `#8FD19E` / `#7BC48C` | `#2E5D4B` / `#244A3C` |
| tree crown / trunk | `#4FA868` / `#7A5A44` | `#3E8A5E` / `#7A5A44` |

Draw it with SwiftUI `Shape`s, not a 30 fps `Canvas`, so sun and cloud animations are interpolated by the render server. The sun moves by animating `progress` linearly over the remaining break time (M10) with one `withAnimation(.linear(duration: remaining))`. Do not tick it per frame.

### 4.2 `BlinkyView` changes (BlinkyView.swift)

- **Rendering:** replace `TimelineView(.animation(minimumInterval: 1/30))` with state-driven animations:
  - a blink every 4.6 s (M12);
  - a slow repeating pupil drift for `.idle`;
  - a 5.7 s loop for `.stretching` (M13).

  When Reduce Motion is on, nothing loops. This is the biggest performance win in the redesign.
- **Moods:** the design uses two extra visual moods. Both are drawings, not features:
  - `.alert`: wide eye, pupil up. Used in the warning peek.
  - `.asleep`: lid shut with lashes, matching the paused icon. Used in the paused menu header and for snooze 5+.

  The reference rig is `Blinky.dc.html`. Pose values: lid edge = `12 + 66 × lid` in a 100-unit box; arms angle `150 − 125 × arms`.
- **Accent:** iris keeps following `Color.accentColor`.

### 4.3 Design tokens (new file `Theme.swift`, or extend `Typography.swift`)

| Token | Light | Dark |
|---|---|---|
| ink | `#29243A` | `#F4F6FF` |
| inkSoft | `#4A4560` | `#BAC2DA` |
| accent | system accent (design default `#2F6FE0`) | system accent (`#6E9BFF`) |
| glass fill | white 60% | white 12% |
| glass edge | ink 12% | white 18% |
| glass hover | white 85% | white 20% |
| glass pressed | white 45% | white 8% |

Contrast was checked to WCAG on the Tokens board. Every text pair is at least 4.5 : 1, with ink on sky at 11 : 1.

Type stays as it is: `Font.blinky` (SF Pro Rounded); thmanyah for Arabic.

Motion tokens are in motion-spec.md as a ready-to-paste `enum Motion`.

## 5. Surface by surface

### 5.1 Status item icon (`MenuBarIcon`, `AppModel.updateIcon`)

- **Lid steps:** keep the 7 lid images and the paused image. Cache them instead of redrawing on each change.
- **Glance (new, M02):** when `clock.remaining ≤ 10` and no session is running, use a glance variant with the pupil at (7.6, 8.6) instead of (9, 7.8). This needs a `glance: Bool` input to `MenuBarIcon.image`.
- **Lid springs open (M03):** when the overlay finishes hiding, swap through 4 pre-rendered frames from lid 0.76 to awake over 300 ms. Under Reduce Motion, swap straight to awake.
- **Acceptance:** with the menu closed and no break due, Instruments shows no redraws of the status item between lid steps.

### 5.2 Menu (`StatusMenu`)

- **Header:** add a first `NSMenuItem` whose `view` is an `NSHostingView` of a new `MenuHeaderView`, 280 pt wide and about 140 pt tall. The board is `MenuBar.dc.html`. It contains:
  - a `HorizonScene` 92 pt tall at `progress = clock.progress`, dark when paused, `still`;
  - a `BlinkyView` at 74 pt in the bottom trailing corner. Its mood is `.asleep` when paused, `.sleepy` when idle-away or past ⅔ of the cycle, otherwise `.idle`;
  - the existing `statusLine` (bold) and `streakLine` (secondary) below.
- **Items:** remove the two disabled text items, because the header now shows that text. Keep every other item, title, order and key equivalent exactly.
- **Accessibility:** the header must set `accessibilityLabel` to `statusLine + ", " + streakLine`, so VoiceOver reads the same text as before.
- **Fallback:** if the header proves awkward in `NSMenu`, the design notes an `NSPopover` option. Do not switch without asking.

### 5.3 Peek (`PeekController`, `PeekView`)

The board is `Peek.dc.html`; the storyboard is `SbPeek.dc.html`; the motions are M06–M08.

- **Panel:** size it to the final `fittingSize` and keep the panel frame fixed. The grow-out happens inside SwiftUI: a trailing-aligned capsule whose width animates from 30 pt to full. Remove the 10 pt frame slide.
- **Content:**
  - a 48 pt `BlinkyView` that rises into the bubble;
  - the text line at 14 pt semibold;
  - for the warning only, ten countdown dots and an 18 pt horizon strip under the bubble.
- **API change:** `show(_ text: String, for seconds: Double = 3.5, style: .warning | .reply(mood:))`. Callers pass:
  - the warning, with `style: .warning`;
  - snooze replies, with a mood from `snoozeCount`: 1 → idle, 2–4 → sleepy, 5+ → asleep. Serious mode always uses idle.
- **Dots:** the dots count the 10 s to the break, one per second. The bubble shows only the first 5 of those seconds, so it hides at 5 dots lit. That is correct.
- **Hiding:** `hide()` plays M08 from current values. `hide(animated: false)` stays instant.
- **Announcement:** keep `announce(text)`, timed when the text lands at 420 ms, or at once under Reduce Motion.

### 5.4 Break overlay (`OverlayController`, `OverlayView`)

The boards are `Overlay.dc.html`, `OverlayLab.dc.html` and `OverlayStates.dc.html`; the motions are M09–M17.

- **Controller:** keep it unchanged: panels, levels, blur, 0.6 s alpha, key window on the main screen.
- **`OverlayView`:** replace the ring card with a full-bleed `HorizonScene(wash: true)` above the existing blur, mirrored for Arabic. Lay out on a 1280 × 800 reference, then scale:
  - **Stack:** centred, top 168. Count 96 pt rounded, tabular digits, with the existing accessibility label. Title 34 pt bold (30 pt when longer than 40 characters, max width 700). Hint 16 pt inkSoft.
  - **Buttons:** 30 pt below the hint, 12 pt apart. Glass capsules, min height 48 pt, 16 pt bold. Skip shows an `esc` keycap inside the button, which replaces the separate "Press Esc to skip" caption; keep the `accessibilityHint`.
  - **Blinky:** 210 pt, 115 pt from the trailing edge, top 568. Mood `.lookingAway`, `.stretching` or `.happy`, as today.
- **Stretch:** `marks: 5` on the arc and a m:ss count.
- **Completion (M15):** the sun lands and grows, the trail fills, and the buttons fade (existing 0.5 s). The done title crossfades.
- **Streak chip:** shown only behind the proposal flag (section 9).
- **Exit (M16):** content choreography runs inside the existing 0.6 s fade-out.
- **Input:** buttons and Esc work from the first frame. Snooze/Skip during the entrance start the exit from current values.
- **Other displays:** each one shows the same view. Only the main display is key, so only it shows the focus ring.

### 5.5 Settings (`SettingsView`)

- **Unchanged:** the form, `@AppStorage` keys, picker values (15/20/25/30/45/60 min; 20/30/45/60 s), toggles and the launch-at-login logic. Window size is 690 × 480.
- **Preview pane:** replace `CountdownRing` with a `HorizonScene` card, about 140 pt tall at `progress 0.35`. It holds the break length count and a 96 pt `BlinkyView(.lookingAway)`. Keep the menu bar chip, the sample line, "Another one" (hidden when Serious) and the stretch label.
- **Motion (M18):** crossfades only. No animation on window open or close beyond the system's.

### 5.6 Onboarding (`OnboardingView`)

- **Unchanged:** pages, copy, `IntervalPickers`, the permission flow, `LaunchAtLoginToggle` and the `onFinish` path.
- **Hero:** a `HorizonScene` plus a `BlinkyView` replaces the hero.
  - **Sun position:** `progress` 0.15, then 0.4, then 0.7 across pages 1–3.
  - **Arc:** hidden on page 1.
  - **Blinky moods:** idle, then lookingAway, then happy.
  - **Hero height:** 288 pt on page 1 and 150 pt after.
- **Page turn (M19):** the sun slides along the arc; the text crossfades with a 12 pt slide in the Next/Back direction, mirrored in Arabic.
- **Allowed (M20):** a check pops when notification status becomes `.authorized`.
- **Open decision:** `LoopingVideo` and `onboarding.mp4` would become unused. Keep them until the owner decides (section 9). Do not delete assets.

## 6. Accessibility checklist

- Reduce Motion is read from `@Environment(\.accessibilityReduceMotion)` in SwiftUI and `NSWorkspace.shared.accessibilityDisplayShouldReduceMotion` in AppKit. Every motion in motion-spec.md lists its alternative.
- VoiceOver text and timing are unchanged. Decorative scenes and Blinky are `accessibilityHidden(true)`, as today.
- Buttons stay real `Button`s with the existing labels, hints and shortcuts. The focus ring is a 3 pt ring plus a 3 pt accent outline.
- Contrast is at least 4.5 : 1 on every scene, light and dark, including text on the washed sky.
- Hit targets are at least 44 pt in the overlay. The peek stays click-through.

## 7. Performance budget

| State | Allowed work |
|---|---|
| Working, menu closed | Status item image swaps only (7 per cycle, plus glance and the open spring) |
| Menu open | Header drawn once; Blinky blink only |
| Peek visible | 600 ms entrance, a 1 Hz dot fade, a 400 ms exit; panel ordered out after |
| Prayer card visible | 1.2 s entrance, one short scene, then gentle loops (beads, blink, light); panel ordered out after |
| Overlay visible | 1.25 s entrance, then the sun's single linear animation, cloud loop, blink, a 1 Hz count; ordered out after |
| Settings / onboarding open | Blink and drift loops; released on close (`WindowPresenter` already tears views down) |

Remove both 30 fps `TimelineView`s, in `BlinkyView` and around `CountdownRing`. The 1 s periodic `TimelineView` for the count stays.

## 8. Suggested order of work (one PR each)

1. **Foundations.** Add `Theme.swift` and `Motion` tokens, add `HorizonScene`, and move `BlinkyView` off the 30 fps timeline with the new `.alert` / `.asleep` poses.
   - *Done when:* existing tests pass, and an Xcode preview shows the scene in light, dark, RTL, wash and done.
2. **Overlay.** Build the new `OverlayView` layout plus M09–M17.
   - *Done when:* a 20 s break, stretch, completion, snooze and Skip/Esc all behave exactly as before, on two displays, with Reduce Motion on and off.
3. **Peek.** Build the grow-out view and the `style` API (M06–M08).
   - *Done when:* the warning shows 5 s, reply moods follow `snoozeCount`, it stays click-through, and VoiceOver still announces.
4. **Status item and menu.** Add the glance and spring frames, and the header view.
   - *Done when:* menu items and shortcuts match section 2, and the header is read by VoiceOver.
5. **Settings and onboarding.** Build the scene preview and pages (M18–M20).
   - *Done when:* every setting still persists, and the permission and login flows are unchanged.
6. **Optional proposals.** Build only those the owner approves.

Tests worth adding, all pure logic and no UI:

- lid step index for a given progress;
- reply mood for a given snooze count;
- title size rule (more than 40 characters gives 30 pt);
- whether the overlay hit area is enabled per session state, if that is factored out.

## 9. Optional proposals and open decisions

| Item | Default |
|---|---|
| Streak chip on the completion screen (the streak is silent there today) | Off |
| M21 onboarding window flies to the status item, then M04 first blink and highlight ring | Off: window closes as today |
| M22 150 ms crossfade between lid images | Off: instant swap |
| Retire `onboarding.mp4` / `LoopingVideo` once the scene hero ships | Keep the files until decided |
| Menu header as `NSPopover` instead of an `NSMenu` header view | `NSMenu` header |

## 10. Canvas board index

| Page | Board | Use it for |
|---|---|---|
| Stage A + B | Main, DirA, DirB, Compare | Product understanding, directions and the reasoning behind Horizon |
| Stage C | Tokens | Colours, type, radii, glass button states, contrast numbers |
| Stage C | Scene, Blinky (component) | `HorizonScene` and `BlinkyView` references |
| Stage C | Overlay, OverlayLab, OverlayStates | Overlay layout and all 12 states (EN/AR, light/dark, Serious, buttons) |
| Stage C | MenuBar | Icon strip (7 lids, glance, paused) and 9 menu states |
| Stage C | Peek | Entrance frames and 12 peek states |
| Stage C | Settings, Onboarding | Interactive references |
| Stage D | Animatic, Sb* (7 journeys) | Timing in context, frame by frame |
| Stage E | Prototype | End-to-end behaviour with real rules; use it to settle "what happens when…" questions |
| Stage F | MotionSpec | Visual version of motion-spec.md |

The values in the `.dc.html` boards (positions, timings, colours) are the source of truth for pixels. This document and motion-spec.md are the source of truth for behaviour.
