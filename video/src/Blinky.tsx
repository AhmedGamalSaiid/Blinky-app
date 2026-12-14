import React, { useId } from "react";
import { ACCENT } from "./theme";

// Same mascot as Blinky/BlinkyView.swift, ported to SVG (100x100 units) so videos match the app.
export type Pose = {
  lid: number; // 0 open, 1 closed
  lowerLid: number;
  look: [number, number]; // pupil offset, fraction of size
  arms: number; // 0 resting, 1 straight up
  armsBySide?: [number, number]; // viewer's left and right arm, when they differ
  shut?: number; // opacity of the closed eye with lashes, over a fully closed lid (the app's .asleep)
  reach?: number; // extra arm length, to hold something above the head
  walk?: number; // step phase in radians while walking
  stretch: number; // body squash, + is taller
  lean: number; // degrees
  hop: number; // lift, fraction of size
  blush: boolean;
};

export const basePose: Pose = { lid: 0.08, lowerLid: 0, look: [0, 0], arms: 0, stretch: 0, lean: 0, hop: 0, blush: false };

export const INK = "#29243A";
const LID = "#FACCAD";

/** Blink amount for time t (seconds); same rhythm as the app. */
export const blinkAt = (t: number) => {
  const p = t % 4.6;
  return p < 0.2 ? Math.sin((p / 0.2) * Math.PI) : 0;
};

export const Blinky: React.FC<{
  pose?: Partial<Pose>;
  size: number;
  iris?: string;
  blink?: number;
  style?: React.CSSProperties;
  cap?: React.ReactNode; // drawn over the ball, origin at its centre, where its radius is 33
  held?: [React.ReactNode, React.ReactNode]; // viewer's left and right hand, origin at the hand
}> = ({
  pose,
  size,
  iris = ACCENT,
  blink = 0,
  style,
  cap,
  held,
}) => {
  const id = useId().replace(/:/g, "");
  const p = { ...basePose, ...pose };
  const lid = p.lid + (1 - p.lid) * blink;
  const rx = 33 * (1 - p.stretch * 0.5);
  const ry = 33 * (1 + p.stretch);
  const lift = p.hop * 100;
  const cx = 50;
  const cy = 78 - ry - lift;
  const line = 2.8;
  const shadowW = 44 * (1 - p.hop * 4);
  const ic = [cx + p.look[0] * 100, cy + p.look[1] * 100 + 1];
  const left = cx - rx - line;
  const right = cx + rx + line;
  const top = cy - ry - line;
  const bottom = cy + ry + line;

  const limbs = [-1, 1].map((side) => {
    const hip = [cx + side * 10, cy + ry * 0.9];
    const phase = p.walk === undefined ? null : p.walk + (side > 0 ? Math.PI : 0);
    const foot = [cx + side * 12 + (phase === null ? 0 : 5 * Math.cos(phase)), 88.5 - lift - (phase === null ? 0 : 3.5 * Math.max(0, Math.sin(phase)))];
    const shoulder = [cx + side * rx * 0.93, cy + ry * 0.12];
    const a = ((150 - 125 * (p.armsBySide?.[side > 0 ? 1 : 0] ?? p.arms)) * Math.PI) / 180;
    const arm = 16 + (p.reach ?? 0);
    const hand = [shoulder[0] + side * arm * Math.sin(a), shoulder[1] - arm * Math.cos(a)];
    const ctrl = [(shoulder[0] + hand[0]) / 2 + side * 2, (shoulder[1] + hand[1]) / 2 + 2];
    return (
      <g key={side}>
        <line x1={hip[0]} y1={hip[1]} x2={foot[0]} y2={foot[1]} stroke={INK} strokeWidth={line} strokeLinecap="round" />
        <ellipse cx={foot[0] + side * 1.5} cy={foot[1]} rx={4.5} ry={2} fill={INK} />
        <path d={`M${shoulder[0]},${shoulder[1]} Q${ctrl[0]},${ctrl[1]} ${hand[0]},${hand[1]}`} stroke={INK} strokeWidth={line} strokeLinecap="round" fill="none" />
        {held && <g transform={`translate(${hand[0]} ${hand[1]})`}>{held[side > 0 ? 1 : 0]}</g>}
        <circle cx={hand[0]} cy={hand[1]} r={2.8} fill={INK} />
      </g>
    );
  });

  const upper = cy - ry + 2 * ry * lid;
  const lower = cy + ry - 2 * ry * p.lowerLid;

  return (
    <svg viewBox="0 0 100 100" width={size} height={size} style={{ overflow: "visible", ...style }}>
      <defs>
        <radialGradient id={`sclera${id}`} cx={(cx - rx * 0.3 - (cx - rx)) / (2 * rx)} cy={(cy - ry * 0.35 - (cy - ry)) / (2 * ry)} r={0.75}>
          <stop offset="0" stopColor="#fff" />
          <stop offset="1" stopColor="#dbdbdb" />
        </radialGradient>
        <radialGradient id={`iris${id}`}>
          <stop offset="0.4" stopColor="#000" stopOpacity={0} />
          <stop offset="1" stopColor="#000" stopOpacity={0.3} />
        </radialGradient>
        <clipPath id={`body${id}`}>
          <ellipse cx={cx} cy={cy} rx={rx} ry={ry} />
        </clipPath>
      </defs>
      <ellipse cx={50} cy={91.25} rx={shadowW / 2} ry={2.25} fill="#000" opacity={0.12} />
      <g transform={`rotate(${p.lean} 50 90)`}>
        {limbs}
        <ellipse cx={cx} cy={cy} rx={rx} ry={ry} fill={`url(#sclera${id})`} />
        <g clipPath={`url(#body${id})`}>
          <circle cx={ic[0]} cy={ic[1]} r={15} fill={iris} />
          <circle cx={ic[0]} cy={ic[1]} r={15} fill={`url(#iris${id})`} stroke={INK} strokeOpacity={0.5} strokeWidth={1.4} />
          <circle cx={ic[0]} cy={ic[1]} r={6.8} fill={INK} />
          <circle cx={ic[0] - 4.5} cy={ic[1] - 5} r={3} fill="#fff" />
          <circle cx={ic[0] + 4} cy={ic[1] + 3.5} r={1.2} fill="#fff" opacity={0.8} />
          {lid > 0.01 && (
            <>
              <path d={`M${right},${upper} Q${cx},${upper + ry * 0.22} ${left},${upper} L${left},${top} L${right},${top} Z`} fill={LID} />
              <path d={`M${right},${upper} Q${cx},${upper + ry * 0.22} ${left},${upper}`} stroke={INK} strokeWidth={line} fill="none" />
            </>
          )}
          {p.lowerLid > 0.01 && (
            <>
              <path d={`M${left},${lower} Q${cx},${lower - ry * 0.5} ${right},${lower} L${right},${bottom} L${left},${bottom} Z`} fill={LID} />
              <path d={`M${left},${lower} Q${cx},${lower - ry * 0.5} ${right},${lower}`} stroke={INK} strokeWidth={line * 0.8} fill="none" />
            </>
          )}
          {!!p.shut && (
            <path
              d={`M30,${cy + 3} C40,${cy + 15} 60,${cy + 15} 70,${cy + 3} M38,${cy + 10} l-3,7 M50,${cy + 12} v7 M62,${cy + 10} l3,7`}
              stroke={INK}
              strokeWidth={line}
              strokeLinecap="round"
              fill="none"
              opacity={p.shut}
            />
          )}
          {p.blush &&
            [-1, 1].map((s) => <ellipse key={s} cx={cx + s * rx * 0.62} cy={cy + ry * 0.5} rx={5} ry={2.5} fill="rgb(255,128,140)" opacity={0.5} />)}
        </g>
        <ellipse cx={cx} cy={cy} rx={rx} ry={ry} fill="none" stroke={INK} strokeWidth={line} />
        {cap && <g transform={`translate(${cx} ${cy}) scale(${rx / 33} ${ry / 33})`}>{cap}</g>}
      </g>
    </svg>
  );
};
