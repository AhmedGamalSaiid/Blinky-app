import React from "react";
import { AbsoluteFill, Composition, Folder, useCurrentFrame, useVideoConfig } from "remotion";
import { Blinky, INK } from "./Blinky";
import { CARD_H, CARD_W, CardProps, go, inOut, PrayerCard, PRAYERS, SceneName, SCENES, spring } from "./PrayerCard";
import { PrayerBeads, PrayerCap, PrayerMat } from "./PrayerProps";
import { FONT, FONT_AR } from "./theme";

// Previews of the prayer cards. Compositions are in points; render with --scale 2 or more.
const FPS = 60;
const FRAMES = 6 * FPS; // 5 s on screen, 0.4 s to fold back, a short rest
const PAD = 30;
const CELL_W = CARD_W + 2 * PAD;
const CELL_H = CARD_H + 60;
const desk = (dark: boolean) => (dark ? "linear-gradient(#1A1F31,#262C42)" : "linear-gradient(#CBD6E4,#E4E9F0)");

type Variant = Omit<CardProps, "t">;
const useT = () => useCurrentFrame() / useVideoConfig().fps;

const Cell: React.FC<Variant & { label?: string; t: number }> = ({ label, t, ...v }) => (
  <div style={{ position: "relative", width: CELL_W, height: CELL_H, background: desk(!!v.dark), overflow: "hidden" }}>
    <div style={{ position: "absolute", left: PAD, top: 14 }}>
      <PrayerCard {...v} t={t} />
    </div>
    {label && (
      <div style={{ position: "absolute", left: 0, right: 0, bottom: 10, textAlign: "center", fontFamily: FONT, fontSize: 13, fontWeight: 600, color: v.dark ? "#BAC2DA" : "#4A4560" }}>{label}</div>
    )}
  </div>
);

const One: React.FC<Variant> = (v) => <Cell {...v} t={useT()} />;

const Grid: React.FC<{ rows: (Variant & { label?: string })[][] }> = ({ rows }) => {
  const t = useT();
  return (
    <AbsoluteFill>
      {rows.map((row, i) => (
        <div key={i} style={{ display: "flex" }}>
          {row.map((v, j) => (
            <Cell key={j} {...v} t={t} />
          ))}
        </div>
      ))}
    </AbsoluteFill>
  );
};

const TITLES: Record<SceneName, string> = { adhan: "1 · Prayer time begins", checkIn: "2 · Check-in", lastCall: "3 · Last call", prayed: "4 · Yes, I prayed", notYet: "5 · Not yet" };
const LOOKS = [
  { name: "English, light", dark: false, ar: false },
  { name: "English, dark", dark: true, ar: false },
  { name: "Arabic, light", dark: false, ar: true },
  { name: "Arabic, dark", dark: true, ar: true },
];
const overview = (still: boolean) => LOOKS.map((l) => SCENES.map((scene) => ({ scene, dark: l.dark, ar: l.ar, still, label: `${TITLES[scene]} · ${l.name}` })));
const PRAYER_LABEL = { fajr: "Fajr, birds", dhuhr: "Dhuhr", asr: "Asr", maghrib: "Maghrib, lanterns", isha: "Isha" };
const skies = (["adhan", "lastCall"] as const).flatMap((scene) =>
  [false, true].map((dark) => PRAYERS.map((prayer) => ({ scene, prayer, dark, ambient: scene === "adhan", label: `${PRAYER_LABEL[prayer]} · ${scene === "adhan" ? "begins" : "last call"}` }))),
);
const ideas = [false, true].map((dark) => [
  { scene: "adhan" as const, dark, jumuah: true, label: "Jumu'ah: larger mosque, lanterns" },
  { scene: "adhan" as const, prayer: "maghrib" as const, dark, openDoor: true, label: "New: the door opens with light" },
  { scene: "checkIn" as const, prayer: "isha" as const, dark, ramadan: true, label: "New: a lantern during Ramadan" },
]);

/** Real size on a 1440 × 900 pt display: menu bar, today's peek for comparison, then the five cards. */
const ActualSize: React.FC<{ dark: boolean; ar: boolean }> = ({ dark, ar }) => {
  const ink = dark ? "#F4F6FF" : INK;
  return (
    <AbsoluteFill style={{ background: desk(dark), fontFamily: ar ? FONT_AR : FONT }} dir={ar ? "rtl" : "ltr"}>
      <div style={{ height: 24, background: dark ? "rgba(0,0,0,.35)" : "rgba(255,255,255,.5)", display: "flex", alignItems: "center", justifyContent: "flex-end", gap: 16, padding: "0 14px", fontSize: 13, color: ink }}>
        <svg width={18} height={18} fill="none" stroke={ink} strokeWidth={1.5} strokeLinecap="round">
          <circle cx={9} cy={7} r={5.75} />
          <circle cx={9} cy={7.8} r={2.2} fill={ink} stroke="none" />
          <path d="M7,12.5 L6,16.5 H4.4 M11,12.5 L12,16.5 H13.6" strokeWidth={1.3} />
        </svg>
        <span>{ar ? "12:04 م" : "12:04 PM"}</span>
      </div>
      <div style={{ padding: "14px 24px", display: "flex", flexWrap: "wrap", gap: 24 }}>
        {SCENES.map((scene) => (
          <PrayerCard key={scene} scene={scene} dark={dark} ar={ar} still t={1} />
        ))}
        <div style={{ width: CARD_W }}>
          <div style={{ display: "inline-flex", alignItems: "center", gap: 10, padding: "8px 16px 8px 8px", borderRadius: 18, background: dark ? "#2C303E" : "#fff", fontSize: 14, fontWeight: 700, color: ink }}>
            <div style={{ width: 48, height: 44, overflow: "hidden" }}>
              <Blinky size={48} cap={<PrayerCap />} pose={{ armsBySide: [0.36, 0.3] }} held={[<PrayerBeads key="b" />, <PrayerMat key="m" open={0.42} />]} />
            </div>
            {ar ? "هل صلّيت الظهر؟" : "Have you prayed Dhuhr?"}
          </div>
          <div dir="ltr" style={{ marginTop: 10, fontFamily: FONT, fontSize: 12, color: dark ? "#BAC2DA" : "#4A4560" }}>Same props at today's 48 pt, for comparison</div>
        </div>
      </div>
    </AbsoluteFill>
  );
};

/** The props, large, to check their drawing. */
const Props: React.FC = () => {
  const t = useT();
  return (
    <AbsoluteFill style={{ background: "#DCEBF7", flexDirection: "row", alignItems: "center", justifyContent: "space-around", fontFamily: FONT }}>
      <Blinky size={330} cap={<PrayerCap />} blink={go(t, 0.5, 0.5) * (1 - go(t, 1.2, 0.5))} />
      <svg width={130} height={300} viewBox="-13 -4 26 60">
        <PrayerBeads pass={go(t % 2.4, 0, 0.45)} follow={go(t % 2.4, 0.55, 0.6)} />
      </svg>
      {[0, 0.42, 1].map((open) => (
        <svg key={open} width={190} height={280} viewBox="-12 -9 34 50">
          <PrayerMat open={open} />
        </svg>
      ))}
    </AbsoluteFill>
  );
};

/** Settings idea: Blinky puts the cap on when prayer reminders are switched on. */
const SettingsCap: React.FC<{ dark: boolean; ar: boolean }> = ({ dark, ar }) => {
  const t = useT();
  const on = go(t, 0.8, 0.2);
  const raise = go(t, 0.9, 0.45);
  const drop = spring(t - 1.45, 0.5, 0.65);
  const down = go(t, 1.95, 0.45);
  const lift = 14 * (1 - drop);
  const arms = 1.22 * raise * (1 - down);
  const reach = Math.max(0, 7.5 + lift) * raise * (1 - down); // hands stay on the brim
  const smile = go(t, 1.9, 0.3) * (1 - go(t, 3.6, 0.45));
  return (
    <AbsoluteFill style={{ background: dark ? "#1E2130" : "#ECEEF2", alignItems: "center", justifyContent: "center", fontFamily: ar ? FONT_AR : FONT }} dir={ar ? "rtl" : "ltr"}>
      <div style={{ width: 440, padding: "14px 18px", borderRadius: 12, background: dark ? "#2C303E" : "#fff", display: "flex", alignItems: "center", gap: 14, color: dark ? "#F4F6FF" : INK }}>
        <Blinky
          size={72}
          pose={{ arms, reach, lowerLid: 0.15 * smile, look: [0, -0.05 * raise * (1 - go(t, 1.9, 0.45))] }}
          cap={raise > 0 && <g opacity={go(t, 1.1, 0.2)}><PrayerCap lift={lift} /></g>}
        />
        <div style={{ flex: 1 }}>
          <div style={{ fontSize: 13, fontWeight: 600 }}>{ar ? "تذكيرات الصلاة" : "Prayer reminders"}</div>
          <div style={{ fontSize: 11, opacity: 0.75, marginTop: 3, lineHeight: 1.35 }}>
            {ar ? "إشعار عند دخول وقت كل صلاة، ثم سؤال للاطمئنان، ثم تذكير قبل انتهاء الوقت." : "A notification at the start of each prayer, a check-in, and one before its time ends."}
          </div>
        </div>
        <div dir="ltr" style={{ width: 38, height: 22, borderRadius: 11, background: `color-mix(in srgb, #2F6FE0 ${on * 100}%, ${dark ? "#555B70" : "#C9CDD6"})`, position: "relative", transform: ar ? "scaleX(-1)" : undefined }}>
          <div style={{ position: "absolute", top: 2, left: 2 + 16 * on, width: 18, height: 18, borderRadius: 9, background: "#fff" }} />
        </div>
      </div>
    </AbsoluteFill>
  );
};

const common = { fps: FPS, durationInFrames: FRAMES };
export const PrayerCompositions: React.FC = () => (
  <Folder name="Prayer">
    {SCENES.map((scene) => (
      <Composition key={scene} id={`Prayer-${scene}`} component={One} {...common} width={CELL_W} height={CELL_H} defaultProps={{ scene, prayer: "dhuhr", dark: false, ar: false, still: false } as Variant} />
    ))}
    <Composition id="Prayer-Overview" component={Grid} {...common} width={CELL_W * 5} height={CELL_H * 4} defaultProps={{ rows: overview(false) }} />
    <Composition id="Prayer-ReduceMotion" component={Grid} {...common} width={CELL_W * 5} height={CELL_H * 4} defaultProps={{ rows: overview(true) }} />
    <Composition id="Prayer-Skies" component={Grid} {...common} width={CELL_W * 5} height={CELL_H * 4} defaultProps={{ rows: skies }} />
    <Composition id="Prayer-Ideas" component={Grid} {...common} width={CELL_W * 3} height={CELL_H * 2} defaultProps={{ rows: ideas }} />
    <Composition id="Prayer-CapBounce" component={Grid} {...common} width={CELL_W * 2} height={CELL_H} defaultProps={{ rows: [[{ scene: "adhan", label: "With the cap settling" }, { scene: "adhan", capBounce: false, label: "Without" }]] as (Variant & { label: string })[][] }} />
    <Composition id="Prayer-ActualSize" component={ActualSize} fps={FPS} durationInFrames={1} width={1440} height={540} defaultProps={{ dark: false, ar: false }} />
    <Composition id="Prayer-Props" component={Props} {...common} width={1200} height={380} />
    <Composition id="Prayer-SettingsCap" component={SettingsCap} {...common} width={480} height={120} defaultProps={{ dark: false, ar: false }} />
  </Folder>
);
