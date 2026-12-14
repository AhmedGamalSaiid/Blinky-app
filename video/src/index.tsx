import React from "react";
import { Composition, registerRoot } from "remotion";
import { Onboarding } from "./Onboarding";
import { StillThere } from "./StillThere";
import { PrayerCompositions } from "./Prayer";
import { Promo, PROMO_FRAMES } from "./Promo";

const Root: React.FC = () => (
  <>
    <Composition id="Onboarding" component={Onboarding} width={1024} height={576} fps={30} durationInFrames={240} />
    <Composition id="StillThere" component={StillThere} width={640} height={360} fps={30} durationInFrames={120} />
    <Composition id="Promo" component={Promo} width={1920} height={1080} fps={30} durationInFrames={PROMO_FRAMES} defaultProps={{ layout: "h" as const }} />
    <Composition id="PromoVertical" component={Promo} width={1080} height={1920} fps={30} durationInFrames={PROMO_FRAMES} defaultProps={{ layout: "v" as const }} />
    <PrayerCompositions />
  </>
);

registerRoot(Root);
