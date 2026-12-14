import React, { useId } from "react";
import { Easing, interpolate } from "remotion";
import { Blinky, INK, Pose } from "./Blinky";
import { BALCONY, Lantern, Mosque, MosqueColors, PrayerBeads, PrayerCap, PrayerMat } from "./PrayerProps";
import { clamp, FONT, FONT_AR } from "./theme";

// The prayer card as it would appear in the peek: 320 × 224 pt, art on top, the line of text below on the bubble.
// Everything is a function of `t` (seconds since the card opened), in points, with the app's own motion tokens.
export type Prayer = "fajr" | "dhuhr" | "asr" | "maghrib" | "isha";
export type SceneName = "adhan" | "checkIn" | "lastCall" | "prayed" | "notYet";
export const SCENES: SceneName[] = ["adhan", "checkIn", "lastCall", "prayed", "notYet"];
export const PRAYERS: Prayer[] = ["fajr", "dhuhr", "asr", "maghrib", "isha"];

export type CardProps = {
  scene: SceneName;
  prayer?: Prayer;
  dark?: boolean;
  ar?: boolean;
  t: number;
  still?: boolean; // Reduce Motion
  jumuah?: boolean;
  ambient?: boolean; // birds at Fajr, lanterns at Maghrib
  openDoor?: boolean;
  ramadan?: boolean;
  capBounce?: boolean;
};

export const CARD_W = 320;
export const ART_H = 180;
export const CARD_H = 224;
export const LIFE = 5; // same time on screen as today's prayer peek

// Motion tokens from Blinky/Theme.swift.
export const outExpo = Easing.bezier(0.16, 1, 0.3, 1);
export const inOut = Easing.bezier(0.42, 0, 0.58, 1);
export const go = (t: number, at: number, dur: number, ease: (x: number) => number = inOut) => interpolate(t, [at, at + dur], [0, 1], { ...clamp, easing: ease });
/** SwiftUI's .spring(response:dampingFraction:), from 0 to 1. */
export const spring = (t: number, response: number, damping: number) => {
  if (t <= 0) return 0;
  const w = (2 * Math.PI) / response;
  const wd = w * Math.sqrt(1 - damping * damping);
  return 1 - Math.exp(-damping * w * t) * (Math.cos(wd * t) + ((damping * w) / wd) * Math.sin(wd * t));
};
/** There and back for ever, like the app's phase loops: `dur` each way. */
const sway = (t: number, dur: number) => {
  const p = (((t % (2 * dur)) + 2 * dur) % (2 * dur)) / dur;
  return inOut(p < 1 ? p : 2 - p);
};
const blinkFrom = (t: number, first: number) => {
  const p = (t - first) % 4.6;
  return t >= first && p < 0.2 ? Math.sin((p / 0.2) * Math.PI) : 0;
};

// MARK: words, all from the app except the two answers

const NAMES: Record<Prayer | "jumuah", [string, string]> = {
  fajr: ["Fajr", "الفجر"],
  dhuhr: ["Dhuhr", "الظهر"],
  asr: ["Asr", "العصر"],
  maghrib: ["Maghrib", "المغرب"],
  isha: ["Isha", "العشاء"],
  jumuah: ["Jumu'ah", "الجمعة"],
};
const ENDS: Record<Prayer, [string, string]> = {
  fajr: ["6:21 AM", "6:21 ص"],
  dhuhr: ["2:38 PM", "2:38 م"],
  asr: ["5:01 PM", "5:01 م"],
  maghrib: ["6:19 PM", "6:19 م"],
  isha: ["11:02 PM", "11:02 م"],
};
export const line = (scene: SceneName, prayer: Prayer, ar: boolean, jumuah = false) => {
  const n = NAMES[jumuah ? "jumuah" : prayer][ar ? 1 : 0];
  const end = ENDS[prayer][ar ? 1 : 0];
  switch (scene) {
    case "adhan":
      return ar ? `حان وقت صلاة ${n}.` : `It's time for ${n}.`;
    case "checkIn":
      return ar ? `هل صلّيت ${n}؟` : `Have you prayed ${n}?`;
    case "lastCall":
      if (prayer === "isha") return ar ? `ينتهي الوقت المختار لصلاة العشاء الساعة ${end}.` : `Isha's preferred time ends at ${end}.`;
      return ar ? `ينتهي وقت صلاة ${n} الساعة ${end}.` : `${n} ends at ${end}.`;
    case "prayed": // new copy, to be approved
      return ar ? `تمّ. لا مزيد من التذكيرات بصلاة ${n}.` : `All set. No more reminders for ${n}.`;
    case "notYet": // new copy, to be approved
      return ar ? `لا بأس. ينتهي وقت صلاة ${n} الساعة ${end}.` : `That's okay. ${n} ends at ${end}.`;
  }
};

// MARK: skies

type Palette = { top: string; bottom: string; glow?: string; far: string; near: string; mosque: MosqueColors; cloud: number; stars: number; sun?: string; track: string };

const DAY: MosqueColors = { wall: "#FBF1DE", shade: "#E8D8BB", dome: "#8FA6D8", domeShade: "#7790C6", window: "#8B7E86" };
const DIM: MosqueColors = { wall: "#C9C3BE", shade: "#A9A3A6", dome: "#6F84B4", domeShade: "#5C71A2", window: "#4B4658" };
const DUSK: MosqueColors = { wall: "#EFD9CB", shade: "#D2B5AF", dome: "#8089BE", domeShade: "#6A73AB", window: "#6B5A72" };
const NIGHT: MosqueColors = { wall: "#8E95B8", shade: "#737BA2", dome: "#5A6BA3", domeShade: "#4A5A90", window: "#30365A" };
const DEEP: MosqueColors = { wall: "#737BA0", shade: "#5D658B", dome: "#4B5B90", domeShade: "#3D4C7E", window: "#252B4A" };
const DARK_TRACK = "rgba(255,255,255,.3)";
const LIGHT_TRACK = "rgba(41,36,58,.25)";

/** [light appearance, dark appearance]. Dark keeps the time of day and turns the light down; it never turns noon into night. */
const SKIES: Record<Prayer, [Palette, Palette]> = {
  fajr: [
    { top: "#5B6DB0", bottom: "#F6CDB9", glow: "#FFC59A", far: "#6FA890", near: "#5C957D", mosque: DUSK, cloud: 0.25, stars: 0.6, track: DARK_TRACK },
    { top: "#1E2750", bottom: "#8A6F8F", glow: "#D98F78", far: "#34604F", near: "#294E41", mosque: NIGHT, cloud: 0.08, stars: 0.8, track: DARK_TRACK },
  ],
  dhuhr: [
    { top: "#9ED1FF", bottom: "#E3F3FF", far: "#8FD19E", near: "#7BC48C", mosque: DAY, cloud: 0.8, stars: 0, sun: "#FFC85C", track: LIGHT_TRACK },
    { top: "#2C5687", bottom: "#7FA6C6", far: "#467F60", near: "#386B50", mosque: DIM, cloud: 0.16, stars: 0, sun: "#F5CE7C", track: DARK_TRACK },
  ],
  asr: [
    { top: "#A3CDEB", bottom: "#FFEBC4", glow: "#FFDF9E", far: "#9CCB8B", near: "#86BC7C", mosque: DAY, cloud: 0.65, stars: 0, sun: "#FFB84D", track: LIGHT_TRACK },
    { top: "#375577", bottom: "#B59A7A", glow: "#D9A968", far: "#54794F", near: "#446743", mosque: DIM, cloud: 0.14, stars: 0, sun: "#F2B765", track: DARK_TRACK },
  ],
  maghrib: [
    { top: "#7A6DB5", bottom: "#FFB48C", glow: "#FF9E66", far: "#6E9577", near: "#5B8267", mosque: DUSK, cloud: 0.25, stars: 0.15, track: DARK_TRACK },
    { top: "#2A2552", bottom: "#A2607A", glow: "#E08A5E", far: "#39584A", near: "#2D483D", mosque: NIGHT, cloud: 0.08, stars: 0.45, track: DARK_TRACK },
  ],
  isha: [
    { top: "#1B2442", bottom: "#3A4675", far: "#2E5D4B", near: "#244A3C", mosque: NIGHT, cloud: 0.07, stars: 0.75, sun: "#F2EBD8", track: DARK_TRACK },
    { top: "#10162C", bottom: "#28325A", far: "#22473A", near: "#1A382E", mosque: DEEP, cloud: 0.05, stars: 0.75, sun: "#E6DFCB", track: DARK_TRACK },
  ],
};

/** Where the sun or moon is on its arc when each step appears. Fajr and Maghrib have no disc, only the glow on the horizon. */
const SUN: Partial<Record<Prayer, [number, number, number]>> = { dhuhr: [0.5, 0.6, 0.88], asr: [0.72, 0.8, 0.93], isha: [0.5, 0.6, 0.88] };
const arcAt = (u: number): [number, number] => [24 + 272 * u, (1 - u) ** 2 * 128 - 160 * u * (1 - u) + u * u * 128];

const Star: React.FC<{ x: number; y: number; r: number }> = ({ x, y, r }) => <circle cx={x} cy={y} r={r} fill="#fff" />;

const Bird: React.FC<{ x: number; y: number; flap: number; s: number; color: string }> = ({ x, y, flap, s, color }) => {
  const up = -3.2 + 5 * flap;
  return <path d={`M${-6 * s},${up * s} Q${-2.6 * s},${-2.4 * s} 0,0 Q${2.6 * s},${-2.4 * s} ${6 * s},${up * s}`} transform={`translate(${x} ${y})`} fill="none" stroke={color} strokeWidth={1.4} strokeLinecap="round" />;
};

// MARK: the scene

/** All the moving values of a scene at time t. A still returns the resting picture. */
const act = (scene: SceneName, t: number, still: boolean, towardMosque: number, capBounce: boolean) => {
  const m = towardMosque; // −1 when the mosque is on the viewer's left
  const drift = still ? 0 : sway(t, 3.5) - 0.5;
  const pose: Partial<Pose> = { look: [drift * 0.03, drift * 0.015], lid: 0.08, armsBySide: [0.02, 0.02] };
  const a = { pose, x: 0, y: 0, rise: still ? 1 : go(t, 0.15, 0.9, outExpo), capLift: 0, capTilt: 0, rings: scene === "adhan", glow: 0, door: 0, sunFrom: 1, swing: 0, pass: 0, follow: 0, blink: 0,
    beads: scene !== "adhan", mat: null as null | { open: number; tilt: number; dx: number; dy: number }, lit: 0 };
  const pop = still ? 1 : spring(t - 0.3, 0.5, 0.65); // Motion.pop, as in M06
  if (scene !== "adhan") a.y = (1 - pop) * 110;

  if (a.beads) {
    pose.armsBySide = [0.36, 0.3];
    a.mat = { open: 0.42, tilt: 4, dx: 0, dy: 0 };
    if (!still) {
      a.swing = 5 * (sway(t, 1.95) * 2 - 1);
      const p = (t - 0.9) % 2.4;
      if (t > 0.9) {
        a.pass = go(p, 0, 0.45);
        a.follow = go(p, 0.55, 0.6);
      }
    }
  }

  switch (scene) {
    case "adhan": {
      const walk = still ? 1 : go(t, 0.3, 0.9, inOut);
      const walking = !still && walk > 0 && walk < 1;
      a.x = -m * (1 - walk) * 110;
      if (walking) {
        pose.walk = -m * walk * Math.PI * 5;
        pose.hop = 0.018 * Math.abs(Math.sin(walk * Math.PI * 5));
        pose.lean = m * 2.5 * Math.sin(walk * Math.PI);
      }
      const settle = still ? 1 : spring(t - 1.2, 0.3, 0.6);
      a.capLift = capBounce ? (walking || (t < 1.2 && !still) ? 2.6 * go(t, 0.3, 0.2) : 2.6 * (1 - settle)) : 0;
      const up = still ? 0 : go(t, 1.35, 0.45) * (1 - go(t, 2.75, 0.45));
      const ahead = still ? 0 : 1 - go(t, 1.35, 0.45);
      pose.look = [m * (0.085 * up + 0.05 * ahead) + (pose.look![0] * (1 - up)), -0.075 * up + pose.look![1] * (1 - up)];
      pose.lid = 0.08 - 0.05 * up;
      a.blink = still ? 0 : blinkFrom(t, 3.4);
      a.door = still ? 1 : go(t, 1.2, 0.9);
      break;
    }
    case "checkIn": {
      const ask = still ? 0.6 : go(t, 1.3, 0.45) * (1 - go(t, 2.45, 0.45)); // once: asking twice would be nagging
      pose.armsBySide = [0.36, 0.3 + 0.2 * ask];
      a.mat = { open: 0.42 + 0.16 * ask, tilt: 4 - 8 * ask, dx: 0, dy: 0 };
      const tilt = still ? 1 : go(t, 1.3, 0.6) - 0.45 * go(t, 2.9, 0.6);
      pose.lean = 5 * tilt;
      pose.lowerLid = 0.12 * (still ? 1 : go(t, 1.3, 0.45));
      a.blink = still ? 0 : blinkFrom(t, 3.5);
      break;
    }
    case "lastCall": {
      a.sunFrom = still ? 1 : go(t, 0.3, 0.9, outExpo);
      a.glow = still ? 1 : go(t, 0.3, 0.9) * (1 - 0.22 * sway(Math.max(0, t - 1.2), 1.95));
      pose.armsBySide = [0.36, 0.46];
      a.mat = { open: 0.42 + 0.58 * (still ? 1 : go(t, 0.75, 0.45)), tilt: 0, dx: 0, dy: 0 };
      a.blink = still ? 0 : blinkFrom(t, 2.4);
      break;
    }
    case "prayed": {
      const shut = still ? 1 : go(t, 0.9, 0.45) * (1 - go(t, 2.7, 0.6));
      const smile = still ? 0 : go(t, 3.0, 0.45); // once the eye is opening again
      pose.lid = 0.06 + 0.94 * shut;
      pose.lowerLid = 0.15 * smile;
      pose.shut = go(shut, 0.75, 0.25);
      pose.blush = still || t > 1.25;
      a.glow = still ? 0.8 : go(t, 1.0, 0.9) * (1 - 0.65 * go(t, 2.3, 0.9));
      a.swing *= still ? 0 : 1 - go(t, 2.7, 0.9);
      if (t > 3.3) a.pass = a.follow = 0;
      break;
    }
    case "notYet": {
      const dip = (at: number, d: number) => go(t, at, d) * (1 - go(t, at + d, d));
      const nod = still ? 0 : dip(0.8, 0.3) + 0.7 * dip(1.45, 0.3);
      pose.stretch = -0.05 * nod;
      pose.look = [pose.look![0], pose.look![1] + 0.05 * nod];
      pose.lid = 0.08 + 0.16 * nod;
      const tuck = still ? 1 : go(t, 2.2, 0.6);
      pose.armsBySide = [0.36, 0.3 - 0.12 * tuck];
      a.mat = { open: 0.42 * (1 - tuck), tilt: 4 + 4 * tuck, dx: -7 * tuck, dy: -7.5 * tuck };
      pose.lowerLid = 0.12 * (still ? 1 : go(t, 2.6, 0.45));
      a.blink = still ? 0 : blinkFrom(t, 3.4);
      break;
    }
  }
  return a;
};

export const PrayerArt: React.FC<CardProps> = ({ scene, prayer = "dhuhr", dark = false, ar = false, t, still = false, jumuah, ambient, openDoor, ramadan, capBounce = true }) => {
  const id = useId().replace(/:/g, "");
  const p = SKIES[prayer][dark ? 1 : 0];
  const m = ar ? 1 : -1;
  const a = act(scene, t, still, m, capBounce);
  const step = scene === "adhan" ? 0 : scene === "checkIn" ? 1 : 2;
  const stops = SUN[prayer];
  const late = scene === "lastCall";
  const sun = stops && arcAt(late ? stops[1] + (stops[2] - stops[1]) * a.sunFrom : stops[Math.min(step, 1)]);
  const glowUp = late ? a.sunFrom : 0;
  const blinkyX = ar ? 106 : 214;
  const size = 118;
  const mosqueScale = jumuah ? 1.12 : 1;
  const baseY = 140;
  const rise = (1 - a.rise) * 118;
  const clouds = still ? 0 : t * (1680 / 80) * 0.25; // M11's pace at this scale
  const lanternLight = jumuah ? [0.8, 0.8, 0.8, 0.8] : ambient && prayer === "maghrib" ? [0, 1, 2, 3].map((i) => (still ? 1 : go(t, 1.3 + i * 0.35, 0.45))) : undefined;

  return (
    <div style={{ position: "absolute", left: 0, top: 0, width: CARD_W, height: ART_H, overflow: "hidden" }}>
      <svg width={CARD_W} height={ART_H} viewBox={`0 0 ${CARD_W} ${ART_H}`} style={{ position: "absolute", inset: 0 }}>
        <defs>
          <linearGradient id={`sky${id}`} x1="0" y1="0" x2="0" y2="1">
            <stop offset="0" stopColor={p.top} />
            <stop offset="0.8" stopColor={p.bottom} />
          </linearGradient>
          {p.glow && (
            <radialGradient id={`hz${id}`}>
              <stop offset="0" stopColor={p.glow} stopOpacity={0.95} />
              <stop offset="1" stopColor={p.glow} stopOpacity={0} />
            </radialGradient>
          )}
          {p.sun && (
            <radialGradient id={`sun${id}`}>
              <stop offset="0" stopColor={p.sun} stopOpacity={0.55} />
              <stop offset="1" stopColor={p.sun} stopOpacity={0} />
            </radialGradient>
          )}
        </defs>
        <rect width={CARD_W} height={ART_H} fill={`url(#sky${id})`} />
        {/* the landscape mirrors for Arabic; Blinky's hands and the moon do not */}
        <g transform={ar ? `translate(${CARD_W} 0) scale(-1 1)` : undefined}>
          <g opacity={p.stars * (prayer === "fajr" ? 1 - 0.5 * glowUp : 1)}>
            {[[66, 22, 1], [128, 14, 0.8], [150, 46, 0.7], [208, 14, 1], [232, 34, 0.8], [272, 16, 1.1], [300, 48, 0.8], [18, 48, 0.8]].map(([x, y, r]) => (
              <Star key={x} x={x} y={y} r={r} />
            ))}
          </g>
          {p.glow && <ellipse cx={prayer === "fajr" ? 130 : 235} cy={prayer === "asr" ? 140 : 138 + (prayer === "maghrib" ? 8 * glowUp : -6 * glowUp)} rx={170} ry={prayer === "asr" ? 60 : 66} fill={`url(#hz${id})`} />}
          <g fill="#fff" opacity={p.cloud}>
            <g transform={`translate(${128 + clouds} 34)`}>
              <rect x={0} y={5} width={40} height={10} rx={5} />
              <rect x={10} y={0} width={19} height={12} rx={6} />
            </g>
            <rect x={262 + clouds} y={30} width={26} height={7.5} rx={3.75} />
          </g>
          {stops && <path d="M24,128 Q160,-80 296,128" fill="none" stroke={p.track} strokeWidth={1.3} strokeLinecap="round" strokeDasharray="0.8 5.2" />}
          {sun && (
            <g transform={`translate(${sun[0]} ${sun[1]})`}>
              <circle r={28} fill={`url(#sun${id})`} />
              {prayer === "isha" ? (
                <path d="M-3,-8.5 A9,9 0 1 1 -3,8.5 A8.8,8.8 0 0 0 -3,-8.5 Z" transform={`scale(${ar ? -1 : 1} 1) rotate(20)`} fill={p.sun} />
              ) : (
                <circle r={9} fill={p.sun} />
              )}
            </g>
          )}
          {ambient &&
            prayer === "fajr" &&
            [0, 1].map((i) => {
              const bt = still ? 2.6 : t;
              return <Bird key={i} x={110 + bt * 30 - i * 17} y={34 + i * 9 - bt * 2.5 + 2 * Math.sin(bt * 1.6 + i)} flap={still ? 0.2 + i * 0.3 : sway(bt + i * 0.17, 0.3)} s={i ? 0.95 : 1.2} color={dark ? "#D9CCE6" : "#3A3458"} />;
            })}
          <ellipse cx={120} cy={222} rx={260} ry={94} fill={p.far} />
          {/* rings from the minaret, for the adhan */}
          {a.rings &&
            [0, 1, 2].map((i) => {
              const start = 1.2 + i * 0.8;
              const f = still ? [0.25, 0.5, 0.75][i] : t < start ? -1 : ((t - start) % 2.4) / 2.4;
              if (f < 0) return null;
              const r = 6 + 44 * Easing.out(Easing.quad)(f);
              const fade = Math.min(1, f / 0.15) * (1 - f);
              return (
                <g key={i} transform={`translate(${88 + BALCONY[0] * mosqueScale} ${baseY + BALCONY[1] * mosqueScale - 4})`} fill="none">
                  <circle r={r} stroke="#FFD98A" strokeWidth={4.5} opacity={fade * 0.5} />
                  <circle r={r} stroke="#FFF6DC" strokeWidth={1.8} opacity={fade * 0.95} />
                </g>
              );
            })}
          <g transform={`translate(88 ${baseY + rise}) scale(${mosqueScale})`}>
            <Mosque colors={p.mosque} glow={a.glow} door={openDoor ? a.door : 0} lanterns={lanternLight} />
          </g>
          {/* the same hill again in front, so the mosque rises from behind it */}
          <ellipse cx={120} cy={234} rx={260} ry={94} fill={p.far} />
          <ellipse cx={235} cy={236} rx={300} ry={96} fill={p.near} />
          {openDoor && <path d={`M96,140 L104,140 L${128},156 L${94},156 Z`} fill="#FFE3A6" opacity={0.5 * a.door} />}
        </g>
        {ramadan && (
          <g transform={`translate(${ar ? 190 : 130} 0) rotate(${still ? 0 : 3 * (sway(t, 1.95) * 2 - 1)})`}>
            <defs>
              <radialGradient id={`fan${id}`}>
                <stop offset="0" stopColor="#FFC766" stopOpacity={0.6} />
                <stop offset="1" stopColor="#FFC766" stopOpacity={0} />
              </radialGradient>
            </defs>
            <line x1={0} y1={-2} x2={0} y2={16} stroke={INK} strokeWidth={1} />
            <Lantern x={0} y={12} light={1} glow={`url(#fan${id})`} s={2.3} />
          </g>
        )}
      </svg>
      <div style={{ position: "absolute", left: blinkyX - size / 2 + a.x, top: 163 - size * 0.9 + a.y }}>
        <Blinky
          size={size}
          pose={a.pose}
          blink={a.blink}
          iris={dark ? "#6E9BFF" : undefined}
          cap={<PrayerCap lift={a.capLift} tilt={a.capTilt} />}
          held={a.beads ? [<PrayerBeads key="b" swing={a.swing - (a.pose.lean ?? 0)} pass={a.pass} follow={a.follow} />, a.mat && <PrayerMat key="m" {...a.mat} />] : undefined}
        />
      </div>
    </div>
  );
};

/** The whole card, growing out of the menu bar like the peek (M06) and folding back (M08). */
export const PrayerCard: React.FC<CardProps> = (props) => {
  const { scene, prayer = "dhuhr", dark = false, ar = false, t, still = false, jumuah } = props;
  const out = t - LIFE;
  const leaving = out > 0;
  const grow = still ? 1 : leaving ? 1 - go(out, 0.1, 0.2, outExpo) : spring(t - 0.12, 0.42, 0.72);
  const opacity = still ? go(t, 0, 0.2) * (1 - go(out, 0, 0.3)) : leaving ? 1 - go(out, 0.25, 0.15, outExpo) : go(t, 0, 0.12, outExpo);
  const seed = still ? 1 : leaving ? 1 - go(out, 0.25, 0.15, outExpo) : go(t, 0, 0.12, outExpo);
  const words = still ? 1 : leaving ? 1 - go(out, 0, 0.15, outExpo) : go(t, 0.42, 0.18, outExpo);
  const w = 30 + (CARD_W - 30) * grow;
  const h = 30 + (CARD_H - 30) * Math.min(1, grow);
  return (
    <div style={{ position: "relative", width: CARD_W, height: CARD_H, opacity, transform: `translateY(${(1 - seed) * -8}px) scale(${0.6 + 0.4 * seed})`, transformOrigin: ar ? "0 0" : "100% 0" }}>
      <div
        style={{
          position: "absolute",
          top: 0,
          [ar ? "left" : "right"]: 0,
          width: w,
          height: h,
          borderRadius: 18 - 3 * (1 - Math.min(1, grow)),
          overflow: "hidden",
          background: dark ? "rgba(44,48,62,.97)" : "rgba(255,255,255,.97)",
          boxShadow: `0 10px 30px rgba(20,24,40,.2), 0 0 0 .5px ${dark ? "rgba(255,255,255,.1)" : "rgba(41,36,58,.08)"}`,
        }}
      >
        <div style={{ position: "absolute", top: 0, [ar ? "left" : "right"]: 0, width: CARD_W, height: CARD_H }}>
          {/* the spring runs a little past full width; the art stretches with it */}
          <div style={{ width: CARD_W, transform: `scale(${Math.max(1, w / CARD_W)})`, transformOrigin: ar ? "0 0" : "100% 0" }}>
            <PrayerArt {...props} />
          </div>
          <div
            dir={ar ? "rtl" : "ltr"}
            style={{
              position: "absolute",
              top: ART_H,
              left: 0,
              right: 0,
              height: CARD_H - ART_H,
              padding: "0 16px",
              display: "flex",
              alignItems: "center",
              fontFamily: ar ? FONT_AR : FONT,
              fontSize: 14,
              fontWeight: ar ? 700 : 600,
              color: dark ? "#F4F6FF" : INK,
              opacity: words,
              transform: `translateY(${(1 - words) * 4}px)`,
              whiteSpace: "nowrap",
            }}
          >
            {line(scene, prayer, ar, jumuah)}
          </div>
        </div>
      </div>
    </div>
  );
};
