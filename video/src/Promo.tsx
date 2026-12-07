import React from "react";
import { AbsoluteFill, Audio, Img, interpolate, Sequence, spring, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import { Blinky, blinkAt, INK, Pose } from "./Blinky";
import { ACCENT, clamp, FONT, INK_SOFT, Sky } from "./theme";

// 40 s promo: tired eyes -> reminder -> break -> happy eyes. Every app picture is a real screenshot (../screenshots).
type Layout = "h" | "v";
const shot = (name: string) => staticFile(`shots/${name}.png`);

const Sfx: React.FC<{ at: number; src: string; volume?: number }> = ({ at, src, volume = 1 }) => (
  <Sequence from={at} layout="none">
    <Audio src={staticFile(`sfx/${src}.wav`)} volume={volume} />
  </Sequence>
);

/** Fades and lifts a scene in, fades it out at the end. Motion only on entrance and exit. */
const Scene: React.FC<{ from: number; dur: number; children: React.ReactNode }> = ({ from, dur, children }) => (
  <Sequence from={from} durationInFrames={dur}>
    <SceneFade dur={dur}>{children}</SceneFade>
  </Sequence>
);
const SceneFade: React.FC<{ dur: number; children: React.ReactNode }> = ({ dur, children }) => {
  const f = useCurrentFrame();
  const o = interpolate(f, [0, 10, dur - 8, dur], [0, 1, 1, 0], clamp);
  return <AbsoluteFill style={{ opacity: o }}>{children}</AbsoluteFill>;
};

/** Headline that builds word by word. */
const Headline: React.FC<{ text: string; size: number; at?: number; color?: string; weight?: number; stagger?: number }> = ({
  text,
  size,
  at = 0,
  color = INK,
  weight = 800,
  stagger = 3,
}) => {
  const f = useCurrentFrame();
  const { fps } = useVideoConfig();
  return (
    <div style={{ fontSize: size, fontWeight: weight, color, lineHeight: 1.08, letterSpacing: -size * 0.02 }}>
      {text.split(" ").map((w, i) => {
        const s = spring({ frame: f - at - i * stagger, fps, config: { damping: 16, stiffness: 140 } });
        return (
          <span key={i} style={{ display: "inline-block", opacity: s, transform: `translateY(${(1 - s) * 0.4 * size}px)`, marginRight: size * 0.25 }}>
            {w}
          </span>
        );
      })}
    </div>
  );
};

const Pop: React.FC<{ at?: number; children: React.ReactNode; style?: React.CSSProperties; from?: number }> = ({ at = 0, children, style, from = 0.6 }) => {
  const f = useCurrentFrame();
  const { fps } = useVideoConfig();
  const s = spring({ frame: f - at, fps, config: { damping: 11, stiffness: 160 } });
  return <div style={{ opacity: Math.min(1, s * 1.5), transform: `scale(${from + (1 - from) * s})`, ...style }}>{children}</div>;
};

/** Text column + picture area; side by side in 16:9, stacked in 9:16. */
const Split: React.FC<{ layout: Layout; text: React.ReactNode; picture: React.ReactNode }> = ({ layout, text, picture }) =>
  layout === "h" ? (
    <AbsoluteFill style={{ flexDirection: "row", alignItems: "center", padding: "0 110px", gap: 70 }}>
      <div style={{ width: 640, flexShrink: 0 }}>{text}</div>
      <div style={{ flex: 1, display: "flex", justifyContent: "center", alignItems: "center", height: "100%" }}>{picture}</div>
    </AbsoluteFill>
  ) : (
    <AbsoluteFill style={{ alignItems: "center", padding: "250px 80px 200px", gap: 80 }}>
      <div style={{ width: "100%", textAlign: "center" }}>{text}</div>
      <div style={{ flex: 1, display: "flex", justifyContent: "center", alignItems: "center", width: "100%" }}>{picture}</div>
    </AbsoluteFill>
  );

const Sub: React.FC<{ children: React.ReactNode; at: number; size: number }> = ({ children, at, size }) => {
  const f = useCurrentFrame();
  const o = interpolate(f, [at, at + 12], [0, 1], clamp);
  return <div style={{ fontSize: size, fontWeight: 500, color: INK_SOFT, marginTop: size * 0.7, opacity: o, lineHeight: 1.3 }}>{children}</div>;
};

/** A screenshot on a soft card with a gentle push-in. `crop` zooms toward the top-centre content. */
const Screen: React.FC<{ src: string; width: number; radius?: number; dur: number; crop?: number }> = ({ src, width, radius = 18, dur, crop = 1 }) => {
  const f = useCurrentFrame();
  const z = crop * interpolate(f, [0, dur], [1, 1.05]);
  return (
    <div style={{ width, borderRadius: radius, overflow: "hidden", boxShadow: "0 30px 80px rgba(30,60,110,0.28)", border: "8px solid #1E1B26", background: "#1E1B26" }}>
      <Img src={src} style={{ width: "100%", display: "block", transform: `scale(${z})`, transformOrigin: "50% 46%", borderRadius: radius - 8 }} />
    </div>
  );
};

const useT = () => useCurrentFrame() / useVideoConfig().fps;

// ---------- scenes ----------

const Hook: React.FC<{ layout: Layout }> = ({ layout }) => {
  const f = useCurrentFrame();
  const t = useT();
  const droop = interpolate(f, [0, 100], [0.22, 0.52], clamp); // iris must still peek out, or it reads as a ball
  const pose: Partial<Pose> = { lid: droop, look: [0, 0.03], lean: Math.sin(t * 1.3) * 3 * interpolate(f, [40, 100], [0, 1], clamp) };
  const big = layout === "h" ? 96 : 104;
  return (
    <Split
      layout={layout}
      text={
        <>
          <Headline text="Staring at screens all day?" size={big} at={6} stagger={5} />
          <Sub at={70} size={layout === "h" ? 40 : 46}>
            Your eyes noticed.
          </Sub>
        </>
      }
      picture={<Blinky size={layout === "h" ? 640 : 760} pose={pose} blink={blinkAt(t + 3) * 0.6} />}
    />
  );
};

const Meet: React.FC<{ layout: Layout }> = ({ layout }) => (
  <AbsoluteFill style={{ alignItems: "center", justifyContent: "center", textAlign: "center", gap: 40 }}>
    <Pop at={4} from={0.3}>
      <Img src={shot("appicon")} style={{ width: layout === "h" ? 360 : 520, filter: "drop-shadow(0 30px 50px rgba(30,60,110,0.3))" }} />
    </Pop>
    <Headline text="Meet Blinky." size={layout === "h" ? 120 : 140} at={18} />
    <div style={{ width: layout === "h" ? 1100 : 880 }}>
      <Sub at={36} size={layout === "h" ? 42 : 50}>
        A tiny menu bar buddy for the 20-20-20 rule.
      </Sub>
    </div>
  </AbsoluteFill>
);

const MenuBar: React.FC<{ layout: Layout }> = ({ layout }) => {
  const f = useCurrentFrame();
  const state = Math.min(3, Math.floor(Math.max(0, f - 30) / 22));
  const minutes = [20, 14, 7, 1][state];
  const iconSize = layout === "h" ? 210 : 200;
  return (
    <Split
      layout={layout}
      text={
        <>
          <Headline text="Lives in your menu bar." size={layout === "h" ? 84 : 86} at={4} />
          <Sub at={26} size={layout === "h" ? 40 : 46}>
            Its eye gets sleepier as your next break gets closer.
          </Sub>
        </>
      }
      picture={
        <Pop at={8}>
          <div
            style={{
              display: "flex",
              alignItems: "center",
              gap: 34,
              padding: "26px 60px 26px 44px",
              borderRadius: 999,
              background: "rgba(255,255,255,0.75)",
              boxShadow: "0 20px 60px rgba(30,60,110,0.2)",
            }}
          >
            <div style={{ position: "relative", width: iconSize, height: iconSize }}>
              {[0, 1, 2, 3].map((i) => (
                <Img key={i} src={shot(`menuicon-${i}`)} style={{ position: "absolute", inset: 0, width: iconSize, opacity: i === state ? 1 : 0 }} />
              ))}
            </div>
            <div style={{ fontSize: iconSize * 0.62, fontWeight: 600, color: INK, fontVariantNumeric: "tabular-nums", width: iconSize * 1.3 }}>{minutes}m</div>
          </div>
        </Pop>
      }
    />
  );
};

const HeadsUp: React.FC<{ layout: Layout }> = ({ layout }) => {
  const f = useCurrentFrame();
  const { fps } = useVideoConfig();
  const drop = spring({ frame: f - 14, fps, config: { damping: 13 } });
  return (
    <Split
      layout={layout}
      text={
        <>
          <Headline text="A heads-up first." size={layout === "h" ? 90 : 100} at={4} />
          <Sub at={24} size={layout === "h" ? 40 : 46}>
            Ten seconds to finish that sentence.
          </Sub>
        </>
      }
      picture={
        <Img
          src={shot("warning")}
          style={{ width: layout === "h" ? 900 : 920, opacity: drop, transform: `translateY(${(1 - drop) * -140}px)` }}
        />
      }
    />
  );
};

const Break: React.FC<{ layout: Layout; dur: number }> = ({ layout, dur }) => (
  <Split
    layout={layout}
    text={
      <>
        <Headline text="Every 20 minutes:" size={layout === "h" ? 72 : 84} at={4} color={ACCENT} />
        <Headline text="look 20 feet away for 20 seconds." size={layout === "h" ? 72 : 84} at={16} />
        <Sub at={46} size={layout === "h" ? 38 : 44}>
          A soft, blurred break on every display. With a joke.
        </Sub>
      </>
    }
    picture={
      <Pop at={6} from={0.85}>
        <Screen src={shot("break")} width={layout === "h" ? 1020 : 920} dur={dur} crop={1.6} />
      </Pop>
    }
  />
);

const Done: React.FC<{ layout: Layout; dur: number }> = ({ layout, dur }) => (
  <Split
    layout={layout}
    text={
      <>
        <Headline text="Eyes refreshed." size={layout === "h" ? 96 : 104} at={4} />
        <Sub at={20} size={layout === "h" ? 42 : 48}>
          Back to it, champ.
        </Sub>
      </>
    }
    picture={<Screen src={shot("done")} width={layout === "h" ? 1020 : 920} dur={dur} crop={1.6} />}
  />
);

const Snooze: React.FC<{ layout: Layout }> = ({ layout }) => {
  const titles = ["Casual Blinker", "Eye Ninja", "Legendary Far-Looker"];
  const chip = layout === "h" ? 34 : 40;
  return (
    <Split
      layout={layout}
      text={
        <>
          <Headline text="Snooze if you must." size={layout === "h" ? 90 : 100} at={4} />
          <Sub at={22} size={layout === "h" ? 40 : 46}>
            Or keep a streak going.
          </Sub>
        </>
      }
      picture={
        <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 46 }}>
          <Pop at={10}>
            <Img src={shot("snooze")} style={{ width: layout === "h" ? 880 : 900 }} />
          </Pop>
          <div style={{ display: "flex", gap: 18, flexWrap: "wrap", justifyContent: "center" }}>
            {titles.map((title, i) => (
              <Pop key={title} at={56 + i * 14}>
                <div
                  style={{
                    fontSize: chip,
                    fontWeight: 700,
                    padding: `${chip * 0.4}px ${chip * 0.8}px`,
                    borderRadius: 999,
                    color: i === 2 ? "#fff" : INK,
                    background: i === 2 ? ACCENT : "rgba(255,255,255,0.8)",
                    boxShadow: "0 10px 30px rgba(30,60,110,0.15)",
                  }}
                >
                  {title}
                </div>
              </Pop>
            ))}
          </div>
        </div>
      }
    />
  );
};

const Calm: React.FC<{ layout: Layout; dur: number }> = ({ layout, dur }) => {
  const items = ["Pauses when you step away", "Never interrupts videos or calls", "Serious mode turns jokes off"];
  const size = layout === "h" ? 38 : 44;
  return (
    <Split
      layout={layout}
      text={
        <>
          <Headline text="Calm by design." size={layout === "h" ? 96 : 104} at={4} />
          <div style={{ marginTop: 36, display: "flex", flexDirection: "column", gap: 18, alignItems: layout === "h" ? "flex-start" : "center" }}>
            {items.map((it, i) => (
              <Pop key={it} at={18 + i * 9} from={0.9}>
                <div style={{ fontSize: size, fontWeight: 600, color: INK, display: "flex", gap: 16, alignItems: "center" }}>
                  <span style={{ color: ACCENT }}>✓</span>
                  {it}
                </div>
              </Pop>
            ))}
          </div>
        </>
      }
      picture={
        <Pop at={8} from={0.9}>
          <Img src={shot("settings")} style={{ width: layout === "h" ? 900 : 860, transform: `scale(${interpolate(useCurrentFrame(), [0, dur], [1, 1.04])})` }} />
        </Pop>
      }
    />
  );
};

const Outro: React.FC<{ layout: Layout }> = ({ layout }) => {
  const f = useCurrentFrame();
  const t = useT();
  const hop = Math.abs(Math.sin(t * 4.5)) * 0.03 * interpolate(f, [0, 10], [0, 1], clamp);
  return (
    <AbsoluteFill style={{ alignItems: "center", justifyContent: "center", textAlign: "center" }}>
      <Pop at={0} from={0.5}>
        <Blinky size={layout === "h" ? 420 : 560} pose={{ lowerLid: 0.17, blush: true, arms: 0.6 + 0.3 * Math.sin(t * 9), hop }} />
      </Pop>
      <Headline text="Blinky" size={layout === "h" ? 130 : 150} at={10} />
      <Sub at={22} size={layout === "h" ? 44 : 52}>
        Look away. Look back. Repeat.
      </Sub>
      <Sub at={34} size={layout === "h" ? 30 : 36}>
        For macOS 14 and later
      </Sub>
    </AbsoluteFill>
  );
};

// ---------- timeline ----------

// Each scene overlaps the next by a few frames so the fades cross.
const S = [
  { from: 0, dur: 125 }, // hook
  { from: 120, dur: 125 }, // meet
  { from: 240, dur: 155 }, // menu bar
  { from: 390, dur: 125 }, // heads-up
  { from: 510, dur: 245 }, // break
  { from: 750, dur: 110 }, // done
  { from: 855, dur: 140 }, // snooze
  { from: 990, dur: 125 }, // calm
  { from: 1110, dur: 90 }, // outro
];
export const PROMO_FRAMES = S[S.length - 1].from + S[S.length - 1].dur;

export const Promo: React.FC<{ layout: Layout }> = ({ layout }) => (
  <AbsoluteFill style={{ fontFamily: FONT, color: INK }}>
    <Sky />
    <Scene {...S[0]}><Hook layout={layout} /></Scene>
    <Scene {...S[1]}><Meet layout={layout} /></Scene>
    <Scene {...S[2]}><MenuBar layout={layout} /></Scene>
    <Scene {...S[3]}><HeadsUp layout={layout} /></Scene>
    <Scene {...S[4]}><Break layout={layout} dur={S[4].dur} /></Scene>
    <Scene {...S[5]}><Done layout={layout} dur={S[5].dur} /></Scene>
    <Scene {...S[6]}><Snooze layout={layout} /></Scene>
    <Scene {...S[7]}><Calm layout={layout} dur={S[7].dur} /></Scene>
    <Scene {...S[8]}><Outro layout={layout} /></Scene>

    {/* Sound: one per motion, timed from each scene's start. Keys under the typed hook, pops on landings,
        whoosh on slides, the app's own chimes for the break. */}
    {[6, 11, 16, 21, 26].map((k) => <Sfx key={k} at={S[0].from + k} src="key" volume={0.5} />)}
    <Sfx at={S[1].from + 2} src="pop" />
    <Sfx at={S[1].from + 18} src="impact" volume={0.7} />
    <Sfx at={S[2].from + 6} src="click" volume={0.8} />
    {[0, 1, 2].map((i) => <Sfx key={i} at={S[2].from + 52 + i * 22} src="pop" volume={0.6} />)}
    <Sfx at={S[3].from + 8} src="whoosh" volume={0.8} />
    <Sfx at={S[4].from + 6} src="ChimeStart" volume={1} />
    <Sfx at={S[5].from + 2} src="ChimeEnd" volume={1} />
    <Sfx at={S[6].from + 10} src="pop" />
    {[0, 1, 2].map((i) => <Sfx key={i} at={S[6].from + 56 + i * 14} src="pop" volume={0.7} />)}
    <Sfx at={S[7].from + 2} src="whoosh" volume={0.7} />
    <Sfx at={S[8].from - 30} src="riser" volume={0.6} />
    <Sfx at={S[8].from} src="impact" volume={0.8} />
  </AbsoluteFill>
);
