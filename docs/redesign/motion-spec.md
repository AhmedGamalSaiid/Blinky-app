# Blinky motion spec

Stage F of the Blinky UI and motion redesign. Direction: Horizon world with Pebble ideas (grow-out peek, native NSMenu with a header view). Design boards: Claude Design canvas "Blinky Redesign", page "Stage F — Motion spec".

Nothing here changes behaviour. Existing durations (overlay fade 0.6 s, completion fade 0.5 s, done hold 2.4 s, warning peek 5 s, snooze peek 3.5 s, peek hide 0.4 s) are kept; new choreography fits inside them. Items tagged **Optional proposal** or **New motion** need a product decision.

## Rules

- **Visible-only rendering.** Every loop (blink, clouds, stretch, sun) is attached to a view that is on screen. Peek and overlay panels call orderOut when hidden, so their animations are removed. The menu header animates only while the menu is open. Nothing ticks for the menu bar between lid steps.
- **No 30 fps TimelineViews.** Replace TimelineView(.animation(minimumInterval: 1/30)) in BlinkyView and the overlay ring with keyframe/repeating animations that the render server interpolates. The 1 s periodic TimelineView for the count stays.
- **Interruptible by default.** Animate from model state with withAnimation / KeyframeAnimator so a new state retargets from the presentation value. The only uninterruptible motion is the overlay fade-out, where input is already ignored today.
- **Reduce Motion.** Read @Environment(\.accessibilityReduceMotion) in SwiftUI and NSWorkspace.shared.accessibilityDisplayShouldReduceMotion in AppKit. Swap every move, scale and spring for an opacity crossfade of 200–600 ms; loops stop; the sun steps once per second.
- **Existing durations are kept.** Overlay fade 0.6 s, completion fade 0.5 s, done hold 2.4 s, peek lifetime 5 s / 3.5 s and peek hide 0.4 s are unchanged. The new choreography fits inside them.
- **Accessibility first.** Motion never delays input: buttons, Esc and VoiceOver announcements work from the first frame. Announcements fire when text lands (peek 420 ms) or at panel show (overlay), as today.

## Duration tokens

| Token | Value | Used for |
|---|---|---|
| `instant` | 0 ms | State swaps: menu bar image steps, language relayout |
| `micro` | 80 ms | Button press scale |
| `quick` | 120 ms | Hover lift, peek seed, dot fade |
| `fast` | 150 ms | Value crossfades, peek text out |
| `base` | 200 ms | Reduce Motion crossfade, copy swaps |
| `snappy` | 300 ms | Icon lid spring, check pop, peek collapse |
| `settle` | 450 ms | Onboarding fly-away |
| `panel` | 600 ms | Overlay panel fade in/out (existing), sun along onboarding arc |
| `rise` | 900 ms | Horizon rise span (150 → 1050 ms) |
| `hold` | 2400 ms | Completion hold (existing) |

## Easing tokens

| Token | CSS | SwiftUI | Used for |
|---|---|---|---|
| `outExpo` | `cubic-bezier(0.16, 1, 0.3, 1)` | `.timingCurve(0.16, 1, 0.3, 1, duration:)` | Things arriving: horizon, text, seed |
| `outBack` | `cubic-bezier(0.34, 1.56, 0.64, 1)` | `.timingCurve(0.34, 1.56, 0.64, 1, duration:)` | Small pops: sun, chip, check, Blinky |
| `inOut` | `cubic-bezier(0.45, 0, 0.55, 1)` | `.easeInOut(duration:)` | State changes in place: sun landing, hills sinking |
| `inExpo` | `cubic-bezier(0.7, 0, 0.84, 0)` | `.timingCurve(0.7, 0, 0.84, 0, duration:)` | Leaving toward a target: onboarding fly-away |
| `linear` | `linear` | `.linear(duration:)` | Time itself: sun travel, cloud drift |

## Spring tokens

| Token | Parameters | SwiftUI | Used for |
|---|---|---|---|
| `spring.peekWidth` | response 0.42, damping 0.72 | `.spring(response: 0.42, dampingFraction: 0.72)` | Peek width growing from the icon |
| `spring.pop` | response 0.5, damping 0.65 | `.spring(response: 0.5, dampingFraction: 0.65)` | Blinky rising into the peek, Blinky hop |
| `spring.lid` | response 0.3, damping 0.6 | `.spring(response: 0.3, dampingFraction: 0.6)` | Icon lid opening after a break (as an image sequence) |

Suggested Swift home (new file, not yet written):

```swift
enum Motion {
    static let quick = 0.12, fast = 0.15, base = 0.2, snappy = 0.3, settle = 0.45, panel = 0.6
    static func outExpo(_ d: Double) -> Animation { .timingCurve(0.16, 1, 0.3, 1, duration: d) }
    static func outBack(_ d: Double) -> Animation { .timingCurve(0.34, 1.56, 0.64, 1, duration: d) }
    static func inExpo(_ d: Double) -> Animation { .timingCurve(0.7, 0, 0.84, 0, duration: d) }
    static let peekWidth = Animation.spring(response: 0.42, dampingFraction: 0.72)
    static let pop = Animation.spring(response: 0.5, dampingFraction: 0.65)
    static let lid = Animation.spring(response: 0.3, dampingFraction: 0.6)
}
```

## Overlay entrance (M09)

| Layer | Start | End | Easing |
|---|---|---|---|
| Panel alpha | 0 ms | 600 ms | linear |
| Hills rise | 150 ms | 1050 ms | outExpo |
| Blinky | 450 ms | 1100 ms | outBack |
| Sun | 500 ms | 900 ms | outBack |
| Count | 600 ms | 950 ms | outExpo |
| Title | 700 ms | 1100 ms | outExpo |
| Hint | 800 ms | 1150 ms | outExpo |
| Buttons | 900 ms | 1250 ms | outExpo |

Exit (M16): text 0–200 ms, Blinky dip 0–300 ms, hills sink 100–500 ms (inOut), panel alpha 0–600 ms.

## Catalogue

### M01 · Menu bar · Lid step (Existing)

- **Trigger:** Clock crosses each ⅙ of the interval
- **Sequence:** Swap template image to the next lid (0.22 + 0.09 × step)
- **Duration:** 0
- **Easing:** instant
- **Interruptible:** n/a
- **Reduce Motion:** Same
- **Rendering cost:** 7 swaps per cycle

### M02 · Menu bar · Glance (New)

- **Trigger:** Remaining ≤ 10 s
- **Sequence:** Swap to the glancing-pupil image; status item tinted
- **Duration:** 0
- **Easing:** instant
- **Interruptible:** Cleared when the break starts or is cancelled
- **Reduce Motion:** Same
- **Rendering cost:** 1 swap

### M03 · Menu bar · Lid springs open (New)

- **Trigger:** Overlay finished hiding after a break, snooze or skip
- **Sequence:** Lid 0.76 → 0.22 as 4 pre-rendered frames over the lid spring
- **Duration:** 300 ms
- **Easing:** spring lid
- **Interruptible:** Jumps to final if the menu opens
- **Reduce Motion:** Single swap to awake
- **Rendering cost:** 4 swaps, then idle

### M04 · Menu bar · First-run blink (New motion)

- **Trigger:** Onboarding window has flown to the icon
- **Sequence:** Lid 0.22 → 1 → 0.22; highlight ring fades out
- **Duration:** 240 ms + ring 1.2 s
- **Easing:** sine / linear
- **Interruptible:** n/a
- **Reduce Motion:** Ring only, no blink
- **Rendering cost:** one-off

### M05 · Menu · Header scene (New)

- **Trigger:** Menu opens (menuNeedsUpdate)
- **Sequence:** Scene drawn once at current progress; Blinky mood from progress; only the blink loop runs while open
- **Duration:** static
- **Easing:** —
- **Interruptible:** Stops on menu close
- **Reduce Motion:** Blinky still
- **Rendering cost:** none after open

### M06 · Peek · Grow out (Replaces 0.35 s fade + 10 pt slide)

- **Trigger:** Warning (10 s before) or snooze reply
- **Sequence:** Seed 0–120 ms: opacity 0→1, scale 0.6→1, y −8→0 · width 120–420 ms · Blinky y +34→0 300–650 ms · text opacity, y 4→0 420–600 ms
- **Duration:** 600 ms
- **Easing:** outExpo, spring peekWidth, spring pop
- **Interruptible:** Yes: hide() reverses from presentation values; a new show() crossfades the text and restarts the lifetime
- **Reduce Motion:** Fade 200 ms, no scale/spring/slide
- **Rendering cost:** 600 ms, then static

### M07 · Peek · Countdown dots (New)

- **Trigger:** Each second while the warning shows
- **Sequence:** One dot dims
- **Duration:** 120 ms
- **Easing:** linear
- **Interruptible:** n/a
- **Reduce Motion:** No fade
- **Rendering cost:** 1 Hz

### M08 · Peek · Fold back (Keeps existing 0.4 s)

- **Trigger:** Lifetime ends (5 s warning, 3.5 s snooze) or hide()
- **Sequence:** Text out 0–150 ms · width to 30 pt 100–300 ms · fade, y −8 250–400 ms
- **Duration:** 400 ms
- **Easing:** outExpo
- **Interruptible:** Not needed; orderOut on completion
- **Reduce Motion:** Fade 300 ms
- **Rendering cost:** 400 ms

### M09 · Overlay · Horizon rises (Replaces 0.92 → 1 spring)

- **Trigger:** startBreak / panel shown
- **Sequence:** Panel alpha 0–600 ms · hills y +170/+230 → 0 150–1050 ms · sun scale 500–900 ms · Blinky 450–1100 ms · count 600–950 · title 700–1100 · hint 800–1150 · buttons 900–1250 (y 10/10/8/8)
- **Duration:** 1250 ms
- **Easing:** outExpo, outBack (sun, Blinky)
- **Interruptible:** Buttons and Esc live from the first frame; Snooze/Skip start the exit from current values
- **Reduce Motion:** Panel fade 600 ms, content static
- **Rendering cost:** 1.25 s, then M10–M13 only

### M10 · Overlay · Sun travels (New)

- **Trigger:** Break running
- **Sequence:** Progress current → 1 along the arc
- **Duration:** break length
- **Easing:** linear
- **Interruptible:** Snooze/skip: freezes, exits with panel
- **Reduce Motion:** Steps once per second
- **Rendering cost:** One Core Animation run; no per-frame redraw

### M11 · Overlay · Clouds drift (New)

- **Trigger:** Overlay visible
- **Sequence:** Two clouds cross in 80 s
- **Duration:** 80 s loop
- **Easing:** linear
- **Interruptible:** Removed with panel
- **Reduce Motion:** Parked
- **Rendering cost:** CA loop, visible only

### M12 · All Blinkys · Blink (Replaces 30 fps TimelineView)

- **Trigger:** Every 4.6 s while visible
- **Sequence:** Lid closes and opens
- **Duration:** 200 ms of every 4.6 s
- **Easing:** keyframes
- **Interruptible:** n/a
- **Reduce Motion:** No blink
- **Rendering cost:** 2 animations / 4.6 s

### M13 · Overlay · Stretch loop (Mood exists; loop is new)

- **Trigger:** Stretch break running
- **Sequence:** Arms raise, lean
- **Duration:** 5.7 s loop
- **Easing:** inOut
- **Interruptible:** n/a
- **Reduce Motion:** Still stretch pose
- **Rendering cost:** CA loop

### M14 · Overlay · Count tick (New)

- **Trigger:** Each second
- **Sequence:** Numeric content transition, counting down
- **Duration:** 200 ms
- **Easing:** inOut
- **Interruptible:** n/a
- **Reduce Motion:** Plain replace
- **Rendering cost:** 1 Hz

### M15 · Overlay · Completion (Keeps existing 0.5 s fade and 2.4 s hold)

- **Trigger:** finishBreak
- **Sequence:** Buttons fade 0–500 ms · sun scale 0.73 → 1 and trail fill 0–500 ms · title crossfade 300 ms · streak chip scale 0.8 → 1 400–800 ms · Blinky hop · hold 2.4 s
- **Duration:** 2.4 s
- **Easing:** inOut, outBack (chip), spring pop (hop)
- **Interruptible:** Skip/Esc during hold closes at once
- **Reduce Motion:** Crossfades only
- **Rendering cost:** ≤ 800 ms of motion

### M16 · Overlay · Horizon sets (Keeps existing 0.6 s)

- **Trigger:** closeOverlay (done, snooze, skip)
- **Sequence:** Text 0–200 ms · Blinky dip 0–300 ms · hills sink 100–500 ms · panel alpha 0–600 ms
- **Duration:** 600 ms
- **Easing:** inOut
- **Interruptible:** No: input ignored during fade-out (as today)
- **Reduce Motion:** Panel fade 600 ms
- **Rendering cost:** 600 ms

### M17 · Overlay buttons · Hover, press, focus (New)

- **Trigger:** Pointer / keyboard
- **Sequence:** Hover lift 1 pt + brighter glass 120 ms · press scale 0.96 80 ms · focus ring immediate
- **Duration:** 80–120 ms
- **Easing:** outExpo
- **Interruptible:** Always
- **Reduce Motion:** Colour only
- **Rendering cost:** on input

### M18 · Settings · Preview reacts (New)

- **Trigger:** Any setting changes
- **Sequence:** Count crossfade 150 ms · sample copy 200 ms · "Another one" collapses 200 ms · stretch note fades 150 ms
- **Duration:** 150–200 ms
- **Easing:** inOut
- **Interruptible:** Latest value wins
- **Reduce Motion:** Instant
- **Rendering cost:** on change

### M19 · Onboarding · Page turn (New)

- **Trigger:** Next / Back
- **Sequence:** Sun slides on arc 600 ms · hero 288 → 150 pt 400 ms · text crossfade + 12 pt slide 250 ms (direction follows Next/Back, mirrored in Arabic)
- **Duration:** 600 ms
- **Easing:** outExpo, inOut (hero)
- **Interruptible:** Yes: retarget from current values
- **Reduce Motion:** Crossfade 200 ms
- **Rendering cost:** 600 ms

### M20 · Onboarding · Permission granted (New)

- **Trigger:** Notification permission returns .authorized
- **Sequence:** Label crossfade 200 ms, check scale 0 → 1 300 ms
- **Duration:** 300 ms
- **Easing:** outBack
- **Interruptible:** n/a
- **Reduce Motion:** Crossfade
- **Rendering cost:** one-off

### M21 · Onboarding · Fly to the eye (New motion)

- **Trigger:** Get started
- **Sequence:** Window scales to 0.1 toward the status item, opacity 1 → 0.4, then closes; then M04
- **Duration:** 450 ms
- **Easing:** inExpo
- **Interruptible:** No
- **Reduce Motion:** Window closes normally
- **Rendering cost:** one-off

### M22 · Menu bar · Lid crossfade (Optional proposal)

- **Trigger:** Each lid step
- **Sequence:** 150 ms crossfade between lid images
- **Duration:** 150 ms
- **Easing:** inOut
- **Interruptible:** n/a
- **Reduce Motion:** Instant
- **Rendering cost:** 7 per cycle

## Prayer scenes (M23–M28)

The prayer card is 320 pt wide: a 320 × 180 picture with the words on the bubble below it. It grows and folds exactly like the peek (M06, M08). Reminders stay 30 s (a click closes them) and answers 3.5 s. No new easing, spring or duration tokens. Times below count from when the card appears.

All five scenes share the mosque rising from behind the hill (150 → 1050 ms, outExpo). Everything has arrived by 1.2 s. VoiceOver gets the words at once; the picture is hidden from it. The words never wait for the scene, only for the card (420 → 600 ms, as M06).

**Reduce Motion, all scenes:** one still picture with the 200 ms fade of M06. Nothing loops, and Blinky doesn't blink.

### M23 · Prayer card · Scenery arrives (New)

- **Trigger:** A prayer reminder, an answer to one, or the answer window opening
- **Sequence:** The mosque rises 150 → 1050 ms. Except at the adhan, Blinky pops up from below from 300 ms. In Ramadan a lantern hangs from the sky and sways ±3°
- **Duration:** 1.05 s; the lantern swings 1.95 s each way
- **Easing:** outExpo; `spring.pop`; inOut
- **Interruptible:** Yes: the card folds away over it (M08)
- **Reduce Motion:** Still picture
- **Rendering cost:** Scenery layers are only moved; Blinky's are redrawn once per cue, never per frame

### M24 · Prayer card · Adhan (New)

- **Trigger:** A prayer begins
- **Sequence:** Blinky walks in 300 → 1200 ms, five steps. The cap settles with one small bounce (1200). The door opens with light (1200 → 2100). Light rings leave the minaret, one every 800 ms. Blinky looks up at the minaret (1350), then at you (2750), and blinks (3400). Jumu'ah: larger mosque, lanterns lit. Maghrib: four lanterns light one by one from 1300, 350 ms apart
- **Duration:** 3.6 s, then only the rings loop (2.4 s each)
- **Easing:** inOut; `spring.lid` for the cap; linear for the rings and the blink
- **Interruptible:** Yes
- **Reduce Motion:** Blinky beside the mosque, door open, three still rings
- **Rendering cost:** Three ring layers scale and fade

### M25 · Prayer card · Check-in (New)

- **Trigger:** The check-in, and the answer window
- **Sequence:** Blinky lifts the mat a little and tilts its head, "shall we?" (1300), then lowers it (2450). Once only: twice would be nagging. The beads sway ±5°, and one bead at a time passes the fingers
- **Duration:** 3.5 s, then beads and blink (M12) loop. Sway 1.95 s each way; a bead every 2.4 s
- **Easing:** inOut
- **Interruptible:** Yes
- **Reduce Motion:** Mat lifted, head tilted, beads still
- **Rendering cost:** 13 bead layers and a string move; the beads never redraw

### M26 · Prayer card · Last call (New)

- **Trigger:** The last reminder before a prayer's time ends
- **Sequence:** The sun or moon sinks along its arc and the windows warm up (300 → 1200 ms). The mat unrolls (750 → 1200). Fajr and Maghrib have no sun in the sky, only its glow at the horizon
- **Duration:** 1.2 s, then the windows breathe between 78% and 100%, 1.95 s each way, with M25's beads
- **Easing:** outExpo for the sun; inOut
- **Interruptible:** Yes
- **Reduce Motion:** Sun low, windows lit, mat open
- **Rendering cost:** As M25, plus one opacity

### M27 · Prayer card · "Yes, I prayed" (New)

- **Trigger:** "Yes" in the notification or the answer window, or "I prayed" in the menu. Not during a break, a call or full-screen video, or while away
- **Sequence:** The eye closes softly and smiles (900 → 1350). The windows glow once (1000 → 1900) and settle (2100 → 3000). The eye opens (2200) and smiles (2450)
- **Duration:** 3.0 s in a 3.5 s card
- **Easing:** inOut
- **Interruptible:** Yes
- **Reduce Motion:** Eye closed and smiling, windows lit
- **Rendering cost:** As M25

### M28 · Prayer card · "Not yet" (New)

- **Trigger:** "Not yet" in the notification or the answer window; same limits as M27
- **Sequence:** Two small nods (800, 1450), the second smaller. The mat rolls up and goes under the arm (2100 → 2700). A small smile (2400)
- **Duration:** 2.85 s in a 3.5 s card
- **Easing:** inOut
- **Interruptible:** Yes
- **Reduce Motion:** Mat under the arm, small smile
- **Rendering cost:** As M25

M18 also covers the Settings preview's cap: it drops on with `spring.pop` when prayer reminders are turned on, and fades with Reduce Motion.
