import React from "react";
import { AbsoluteFill, Easing, interpolate, useCurrentFrame } from "remotion";
import { Blinky } from "./Blinky";
import { clamp, Sky } from "./theme";

// 4 s loop for the "Are you still here?" bubble. No words, so it works in every language.
// Blinky looks left, looks right, leans in close and waves. Last frame matches the first.
// The app holds the frame at 2 s under Reduce Motion, so Blinky is already close by then.
const ease = { ...clamp, easing: Easing.inOut(Easing.cubic) };

export const StillThere: React.FC = () => {
  const frame = useCurrentFrame();
  const look = interpolate(frame, [4, 12, 22, 32, 42, 50], [0, -1, -1, 1, 1, 0], ease);
  const near = interpolate(frame, [44, 58, 102, 116], [0, 1, 1, 0], ease);
  const wave = interpolate(frame, [58, 66, 94, 102], [0, 1, 1, 0], ease);
  const blink = [54, 106].reduce((b, at) => b + interpolate(frame, [at, at + 3, at + 6], [0, 1, 0], clamp), 0);
  const swing = wave * Math.sin(((frame - 58) / 11) * Math.PI * 2);

  return (
    <AbsoluteFill>
      <Sky />
      <div style={{ position: "absolute", left: 180, top: 62, transform: `scale(${1 + 0.35 * near})`, transformOrigin: "50% 70%" }}>
        <Blinky
          size={280}
          blink={blink}
          pose={{
            look: [0.085 * look, -0.01 * Math.abs(look)],
            lean: 5 * look + 4 * swing,
            arms: 0.75 * wave + 0.2 * swing,
            stretch: 0.04 * near,
            lid: 0.08 * (1 - near),
          }}
        />
      </div>
    </AbsoluteFill>
  );
};
