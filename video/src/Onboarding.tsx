import React from "react";
import { AbsoluteFill, Easing, interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Blinky, blinkAt, INK } from "./Blinky";
import { ACCENT, clamp, FONT, INK_SOFT, Sky } from "./theme";

// 8 s loop for the first onboarding screen. Last frame matches the first, so it loops without a seam.
// The "20" never moves; the words around it change. Blinky acts out each part of the rule.
const BEATS = [
  { from: 0, to: 80, before: "Every", after: "minutes", note: "of screen time" },
  { from: 80, to: 160, before: "Look", after: "feet away", note: "that's about 6 metres" },
  { from: 160, to: 240, before: "For", after: "seconds", note: "then back to it" },
];

const Word: React.FC<{ text: string; frame: number; from: number; to: number; size: number; color?: string; weight?: number }> = ({
  text,
  frame,
  from,
  to,
  size,
  color = INK,
  weight = 700,
}) => {
  const enter = interpolate(frame, [from, from + 10], [0, 1], { ...clamp, easing: Easing.out(Easing.cubic) });
  const exit = interpolate(frame, [to - 9, to - 1], [0, 1], // fully gone on the last frame so the loop has no seam
    { ...clamp, easing: Easing.in(Easing.cubic) });
  return (
    <div
      style={{
        fontSize: size,
        fontWeight: weight,
        color,
        opacity: enter * (1 - exit),
        transform: `translateY(${(1 - enter) * 18 - exit * 18}px)`,
        whiteSpace: "nowrap",
      }}
    >
      {text}
    </div>
  );
};

export const Onboarding: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const t = frame / fps;

  // Beat 1: lids droop with screen time. Beat 2: eyes snap open and look far right. Beat 3: happy hop, then settle.
  const droop = interpolate(frame, [8, 70], [0, 0.5], clamp) * interpolate(frame, [78, 86], [1, 0], clamp);
  const lookRight = interpolate(frame, [84, 98], [0, 1], { ...clamp, easing: Easing.inOut(Easing.cubic) }) * interpolate(frame, [158, 170], [1, 0], clamp);
  const happy = interpolate(frame, [166, 176], [0, 1], clamp) * interpolate(frame, [222, 236], [1, 0], clamp);
  const hop = happy * Math.abs(Math.sin((frame - 166) / 4.5)) * 0.035;
  const pose = {
    lid: 0.08 + droop,
    look: [0.075 * lookRight, -0.045 * lookRight] as [number, number],
    lowerLid: 0.17 * happy,
    blush: happy > 0.3,
    arms: 0.6 * happy + 0.15 * lookRight,
    hop,
  };
  const blink = frame > 176 && frame < 222 ? 0 : blinkAt(t + 1.2);

  // The far tree perks up when Blinky looks at it. ("Wave at it. It's lonely.")
  const hi = interpolate(frame, [100, 110], [0, 1], { ...clamp, easing: Easing.out(Easing.back(2)) }) * interpolate(frame, [148, 158], [1, 0], clamp);
  // Countdown ring around Blinky in beat 3.
  const ring = interpolate(frame, [164, 224], [0, 1], clamp);
  const ringOpacity = interpolate(frame, [160, 168, 226, 236], [0, 1, 1, 0], clamp);
  const bump = interpolate(frame % (BEATS[0].to - BEATS[0].from), [0, 6, 18], [0, 1, 0], clamp); // the 20 nods at each new beat

  return (
    <AbsoluteFill style={{ fontFamily: FONT }}>
      <Sky />
      {/* far tree on the hill */}
      <svg width={1024} height={576} style={{ position: "absolute", inset: 0 }}>
        <g transform={`translate(905 434) scale(${1 + 0.35 * hi})`}>
          <rect x={-2.5} y={-16} width={5} height={16} rx={2} fill="#7A5A44" />
          <circle cx={0} cy={-22} r={12} fill="#4FA868" />
        </g>
        <text x={905} y={392 - 10 * hi} textAnchor="middle" fontSize={22} fontWeight={700} fill={INK} opacity={hi}>
          hi!
        </text>
        <g opacity={ringOpacity} transform="translate(250 300) rotate(-90)">
          <circle r={150} fill="none" stroke={INK} strokeOpacity={0.1} strokeWidth={10} />
          <circle r={150} fill="none" stroke={ACCENT} strokeWidth={10} strokeLinecap="round" strokeDasharray={`${ring * 942} 942`} />
        </g>
      </svg>
      <div style={{ position: "absolute", left: 120, top: 165 }}>
        <Blinky size={260} pose={pose} blink={blink} />
      </div>

      <div style={{ position: "absolute", left: 520, top: 118, width: 460 }}>
        {BEATS.map((b) => (
          <div key={b.from} style={{ position: "absolute", top: 0 }}>
            <Word text={b.before} frame={frame} from={b.from} to={b.to} size={40} weight={600} />
          </div>
        ))}
        <div
          style={{
            position: "absolute",
            top: 36,
            fontSize: 168,
            fontWeight: 800,
            color: ACCENT,
            letterSpacing: -6,
            transform: `scale(${1 + 0.05 * bump})`,
            transformOrigin: "left center",
          }}
        >
          20
        </div>
        {BEATS.map((b) => (
          <div key={b.from} style={{ position: "absolute", top: 228 }}>
            <Word text={b.after} frame={frame} from={b.from + 3} to={b.to} size={52} weight={700} />
            <Word text={b.note} frame={frame} from={b.from + 8} to={b.to} size={24} weight={500} color={INK_SOFT} />
          </div>
        ))}
      </div>
    </AbsoluteFill>
  );
};
