import React, { useId } from "react";
import { INK } from "./Blinky";

// What Blinky wears and carries in the prayer scenes, and the mosque beside it.
// Simple and generic on purpose: no real mosque, no writing anywhere.
const TAU = Math.PI * 2;
const CREAM = "#FBF4E6";
const THREAD = "#4E8FA3";

/** Close-fitting rounded cap. Origin is the centre of Blinky's ball (radius 33); the brim stays above the pupil. */
export const PrayerCap: React.FC<{ lift?: number; tilt?: number }> = ({ lift = 0, tilt = 0 }) => {
  const id = useId().replace(/:/g, "");
  const shape = "M-27.5,-19.5 C-28,-32 -20,-39.5 0,-39.5 C20,-39.5 28,-32 27.5,-19.5 Q0,-25.5 -27.5,-19.5 Z";
  return (
    <g transform={`translate(0 ${-lift}) rotate(${tilt})`}>
      <defs>
        <clipPath id={`cap${id}`}>
          <path d={shape} />
        </clipPath>
      </defs>
      <path d={shape} fill={CREAM} />
      <g clipPath={`url(#cap${id})`}>
        <path d="M30,-45 L30,-15 L14,-15 Q22,-32 8,-45 Z" fill="#E7DBC3" opacity={0.75} />
        {/* seams of the crown, then the stitched band */}
        <path d="M-11,-29.5 Q-9,-36 0,-39.5 Q9,-36 11,-29.5" fill="none" stroke="#D8C9AB" strokeWidth={1.1} />
        <path d="M-29,-26.5 Q0,-33 29,-26.5" fill="none" stroke={THREAD} strokeWidth={1.3} />
        {[-22, -14.7, -7.35, 0, 7.35, 14.7, 22].map((x) => {
          const y = -26.4 + (x * x) / 150;
          return <path key={x} d={`M${x},${y - 2} L${x + 2.2},${y} L${x},${y + 2} L${x - 2.2},${y} Z`} fill={THREAD} />;
        })}
      </g>
      <path d={shape} fill="none" stroke={INK} strokeWidth={2.4} strokeLinejoin="round" />
    </g>
  );
};

// The string is a drop-shaped loop hanging from the hand; beads sit on it at even distances.
const LOOP_W = 8.6;
const LOOP_H = 25;
const loopAt = (theta: number): [number, number] => [LOOP_W * Math.sin(theta) * Math.sin(theta / 2), (LOOP_H * (1 - Math.cos(theta))) / 2];
const SAMPLES = Array.from({ length: 241 }, (_, i) => loopAt((i / 240) * TAU));
const LENGTHS = SAMPLES.reduce<number[]>((a, p, i) => [...a, i ? a[i - 1] + Math.hypot(p[0] - SAMPLES[i - 1][0], p[1] - SAMPLES[i - 1][1]) : 0], []);
const LOOP = LENGTHS[240];
const onString = (s: number): [number, number] => {
  const d = ((s % LOOP) + LOOP) % LOOP;
  const i = Math.max(1, LENGTHS.findIndex((l) => l >= d));
  const f = (d - LENGTHS[i - 1]) / (LENGTHS[i] - LENGTHS[i - 1]);
  return [0, 1].map((k) => SAMPLES[i - 1][k] + f * (SAMPLES[i][k] - SAMPLES[i - 1][k])) as [number, number];
};
const BEADS = 13;
const GAP = 4.5; // bare string on each side of the fingers
const SPACING = (LOOP - 2 * GAP) / BEADS; // one slot more than the beads, for the one that is moving

/** Bead string with a tassel, hanging from the hand. `pass` 0→1 moves one bead past the fingers; `follow` 0→1 lets the rest slide up. */
export const PrayerBeads: React.FC<{ swing?: number; pass?: number; follow?: number }> = ({ swing = 0, pass = 0, follow = 0 }) => {
  return (
    <g transform={`rotate(${swing})`}>
      <path d={`M${SAMPLES.map((p) => p.join(",")).join("L")}`} fill="none" stroke={INK} strokeWidth={0.8} />
      {/* leader bead, knot and tassel */}
      <g transform={`translate(0 ${LOOP_H})`}>
        {[-2.4, -0.8, 0.8, 2.4].map((x) => (
          <line key={x} x1={x * 0.3} y1={5.5} x2={x} y2={13} stroke="#D99A2B" strokeWidth={1.3} strokeLinecap="round" />
        ))}
        <rect x={-1.5} y={0.5} width={3} height={5.8} rx={1.5} fill="#D99A2B" stroke={INK} strokeWidth={0.6} />
      </g>
      {Array.from({ length: BEADS }, (_, i) => {
        // The moving bead goes back over the top of the loop, behind the fingers, to the free slot at the end.
        const [x, y] = onString(i === 0 ? GAP - pass * 2 * GAP - follow * SPACING : GAP + (i - follow) * SPACING);
        return (
          <g key={i}>
            <circle cx={x} cy={y} r={1.95} fill="#A65F2E" stroke={INK} strokeWidth={0.6} />
            <circle cx={x - 0.6} cy={y - 0.6} r={0.55} fill="#F3CDA0" />
          </g>
        );
      })}
    </g>
  );
};

const MAT = "#2F6E8C";
const MAT_DARK = "#235670";
const GOLD = "#F2D9A0";
const MAT_W = 24;
const MAT_H = 33;

/** Prayer mat held by its roll: `open` 0 is rolled up, 1 hangs fully open and shows the plain arch. */
export const PrayerMat: React.FC<{ open?: number; tilt?: number; dx?: number; dy?: number }> = ({ open = 0, tilt = 0, dx = 0, dy = 0 }) => {
  const id = useId().replace(/:/g, "");
  const drop = open * MAT_H;
  const r = 6.4 - 2.2 * open; // the roll gets thinner as the mat leaves it
  const x0 = -8;
  const x1 = x0 + MAT_W;
  const mid = (x0 + x1) / 2;
  return (
    <g transform={`translate(${dx} ${dy}) rotate(${tilt})`}>
      <defs>
        <clipPath id={`mat${id}`}>
          <rect x={x0 - 2} y={0} width={MAT_W + 4} height={drop + 6} />
        </clipPath>
      </defs>
      {drop > 0.5 && (
        <g clipPath={`url(#mat${id})`}>
          <g transform={`translate(0 ${drop - MAT_H})`}>
            {Array.from({ length: 9 }, (_, i) => (
              <line key={i} x1={x0 + 1.4 + i * 2.65} y1={MAT_H} x2={x0 + 1.4 + i * 2.65} y2={MAT_H + 3} stroke={GOLD} strokeWidth={1} strokeLinecap="round" />
            ))}
            <rect x={x0} y={-8} width={MAT_W} height={MAT_H + 8} fill={MAT} stroke={INK} strokeWidth={1.2} />
            <rect x={x0 + 2.2} y={-8} width={MAT_W - 4.4} height={MAT_H + 5.6} fill="none" stroke={GOLD} strokeWidth={0.9} />
            {/* one plain pointed arch */}
            <path
              d={`M${mid - 6.6},${MAT_H - 4.6} L${mid - 6.6},18 Q${mid - 6.4},12.5 ${mid},7.5 Q${mid + 6.4},12.5 ${mid + 6.6},18 L${mid + 6.6},${MAT_H - 4.6} Z`}
              fill={MAT_DARK}
              stroke={GOLD}
              strokeWidth={1.3}
              strokeLinejoin="round"
            />
          </g>
        </g>
      )}
      {/* the roll, seen slightly from its outer end */}
      <rect x={x0} y={-r} width={MAT_W} height={2 * r} rx={1.5} fill={MAT} stroke={INK} strokeWidth={1.4} />
      <rect x={x0 + 0.8} y={r * 0.35} width={MAT_W - 1} height={r * 0.5} fill={MAT_DARK} />
      {[x0 + 3.4, x1 - 5.2].map((x) => (
        <line key={x} x1={x} y1={-r + 0.8} x2={x} y2={r - 0.8} stroke={GOLD} strokeWidth={1.3} />
      ))}
      <ellipse cx={x1} cy={0} rx={r * 0.5} ry={r} fill={GOLD} stroke={INK} strokeWidth={1.4} />
      <path
        d={`M${x1 + r * 0.12},0 a${r * 0.12},${r * 0.28} 0 1 0 ${-r * 0.2},${r * 0.3} a${r * 0.26},${r * 0.55} 0 1 0 ${r * 0.05},${-r * 0.95}`}
        fill="none"
        stroke={MAT}
        strokeWidth={1}
        strokeLinecap="round"
      />
    </g>
  );
};

/** Crescent with its horns up, so it reads the same when the scene is mirrored. */
const Finial: React.FC<{ x: number; y: number; s?: number }> = ({ x, y, s = 1 }) => (
  <g transform={`translate(${x} ${y}) scale(${s})`}>
    <line x1={0} y1={0} x2={0} y2={-6} stroke="#D9A441" strokeWidth={1.6} />
    <path d="M-4,-14.4 A5.2,5.2 0 1 0 4,-14.4 A4,4 0 1 1 -4,-14.4 Z" fill="#D9A441" />
  </g>
);

export type MosqueColors = { wall: string; shade: string; dome: string; domeShade: string; window: string };

/** Where the light rings start: the minaret's balcony, from the middle of the mosque's base. */
export const BALCONY: [number, number] = [-49, -80];

const arch = (x: number, base: number, w: number, h: number) =>
  `M${x - w / 2},${base} V${base - h + w * 0.62} Q${x - w / 2},${base - h + w * 0.2} ${x},${base - h} Q${x + w / 2},${base - h + w * 0.2} ${x + w / 2},${base - h + w * 0.62} V${base} Z`;

const WINDOWS = [arch(-22, -11, 8, 16), arch(46, -11, 8, 16), arch(-6, -11, 8, 16), arch(30, -11, 8, 16), arch(-49, -52, 4, 9), arch(-49, -30, 4, 9)];
const DOOR = arch(12, 0, 14, 28);

/** Generic mosque: dome, one minaret, crescent. Origin is the middle of its base; about 125 × 120. */
export const Mosque: React.FC<{ colors: MosqueColors; glow?: number; door?: number; lanterns?: number[] }> = ({ colors: c, glow = 0, door = 0, lanterns }) => {
  const id = useId().replace(/:/g, "");
  return (
    <g>
      <defs>
        <radialGradient id={`glow${id}`}>
          <stop offset="0" stopColor="#FFC766" stopOpacity={0.6} />
          <stop offset="1" stopColor="#FFC766" stopOpacity={0} />
        </radialGradient>
      </defs>
      {/* minaret */}
      <rect x={-55} y={-78} width={12} height={90} fill={c.wall} />
      <rect x={-47} y={-78} width={4} height={90} fill={c.shade} />
      <rect x={-53} y={-92} width={8} height={14} fill={c.wall} />
      <rect x={-48} y={-92} width={3} height={14} fill={c.shade} />
      <rect x={-58.5} y={-80} width={19} height={4} rx={1.5} fill={c.shade} />
      <path d="M-55,-92 Q-54.5,-99 -49,-105 Q-43.5,-99 -43,-92 Z" fill={c.dome} />
      <path d="M-49,-105 Q-43.5,-99 -43,-92 H-47 Q-46,-99 -49,-105 Z" fill={c.domeShade} />
      <Finial x={-49} y={-104} s={0.8} />
      {/* dome on its drum */}
      <rect x={-12} y={-46} width={48} height={10} fill={c.shade} />
      <path d="M-13,-45 C-20,-62 -2,-74 12,-84 C26,-74 44,-62 37,-45 Z" fill={c.dome} />
      <path d="M12,-84 C26,-74 44,-62 37,-45 H24 C30,-60 24,-73 12,-84 Z" fill={c.domeShade} />
      <Finial x={12} y={-83} />
      {/* hall */}
      <rect x={-33} y={-37} width={90} height={50} fill={c.wall} />
      <rect x={-35} y={-40} width={94} height={4.5} rx={1.5} fill={c.shade} />
      <path d={arch(12, 0, 24, 36)} fill={c.shade} />
      <path d={DOOR} fill={c.window} />
      {WINDOWS.map((d) => (
        <path key={d} d={d} fill={c.window} />
      ))}
      {door > 0 && (
        <g opacity={door}>
          <path d={DOOR} fill="#FFD98F" />
          <ellipse cx={12} cy={-8} rx={26} ry={24} fill={`url(#glow${id})`} />
        </g>
      )}
      {glow > 0 && (
        <g opacity={glow}>
          {WINDOWS.map((d) => (
            <path key={d} d={d} fill="#FFCB6B" />
          ))}
          <path d={DOOR} fill="#FFD98F" />
          {[-22, -6, 12, 30, 46].map((x) => (
            <circle key={x} cx={x} cy={-18} r={17} fill={`url(#glow${id})`} />
          ))}
        </g>
      )}
      {lanterns && (
        <g>
          <path d="M-43,-70 Q-14,-28 12,-50 Q38,-30 58,-40" fill="none" stroke={INK} strokeOpacity={0.45} strokeWidth={0.8} />
          {[[-31, -56.5], [-13, -45], [31, -42], [47, -38.5]].map(([x, y], i) => (
            <Lantern key={x} x={x} y={y} light={lanterns[i] ?? 0} glow={`url(#glow${id})`} />
          ))}
        </g>
      )}
    </g>
  );
};

export const Lantern: React.FC<{ x: number; y: number; light: number; glow: string; s?: number }> = ({ x, y, light, glow, s = 1 }) => (
  <g transform={`translate(${x} ${y}) scale(${s})`}>
    <circle cx={0} cy={6} r={13} fill={glow} opacity={light} />
    <line x1={0} y1={0} x2={0} y2={2} stroke={INK} strokeWidth={0.8} />
    <path d="M-2.6,4 L0,1.6 L2.6,4 L3.4,8 L2,11 H-2 L-3.4,8 Z" fill="#8A6A4A" />
    <path d="M-2,4.6 H2 L2.6,8 L1.5,10.2 H-1.5 L-2.6,8 Z" fill="#FFE2A0" opacity={0.15 + 0.85 * light} />
  </g>
);
