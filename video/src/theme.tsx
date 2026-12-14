import React from "react";
import { continueRender, delayRender, staticFile } from "remotion";

export const FONT = "BlinkyRounded, ui-rounded, -apple-system, system-ui, sans-serif";
export const FONT_AR = "BlinkyArabic, -apple-system, system-ui, sans-serif";
export const ACCENT = "#2F6FE0";
export const INK_SOFT = "rgba(41,36,58,0.65)";
const SKY_TOP = "#9ED1FF";
const SKY_BOTTOM = "#E3F3FF";
const GRASS = "#8FD19E";

// SF Pro Rounded and thmanyah sans, copied in by scripts/setup.sh (not committed). Falls back quietly if missing.
const handle = typeof document !== "undefined" ? delayRender("font") : null;
if (handle !== null) {
  Promise.allSettled(
    [
      new FontFace("BlinkyRounded", `url(${staticFile("fonts/SFNSRounded.ttf")})`, { weight: "100 900" }),
      new FontFace("BlinkyArabic", `url(${staticFile("fonts/thmanyahsans-Regular.otf")})`, { weight: "400" }),
      new FontFace("BlinkyArabic", `url(${staticFile("fonts/thmanyahsans-Bold.otf")})`, { weight: "700" }),
    ].map((face) => face.load().then((f) => document.fonts.add(f))),
  ).finally(() => continueRender(handle));
}

/** Calm sky with a far-away hill: the thing you're meant to look at. Same scene as the app icon. */
export const Sky: React.FC = () => (
  <div style={{ position: "absolute", inset: 0, background: `linear-gradient(${SKY_TOP}, ${SKY_BOTTOM})` }}>
    <div
      style={{
        position: "absolute",
        left: "-20%",
        right: "-20%",
        bottom: "-38%",
        height: "60%",
        borderRadius: "50%",
        background: GRASS,
      }}
    />
  </div>
);

export const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;
