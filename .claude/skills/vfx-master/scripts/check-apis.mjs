#!/usr/bin/env node
// Confere na documentacao oficial se as propriedades usadas pela base ainda existem e se ficaram obsoletas.
// So faz leitura (GET) em create.roblox.com. Uso: node .claude/skills/vfx-master/scripts/check-apis.mjs
const APIS = {
  ParticleEmitter: "Rate Lifetime Size Transparency Color Squash Orientation LightEmission LightInfluence Brightness ZOffset TimeScale Shape ShapeStyle ShapeInOut ShapePartial Drag Acceleration VelocityInheritance LockedToPart SpreadAngle WindAffectsDrag FlipbookLayout FlipbookMode FlipbookFramerate FlipbookStartRandom FlipbookBlendFrames FlipbookSizeX FlipbookSizeY FlipbookIncompatible Emit Clear",
  Beam: "Attachment0 Attachment1 CurveSize0 CurveSize1 Segments TextureSpeed TextureMode TextureLength Width0 Width1 ZOffset FaceCamera SetTextureOffset",
  Trail: "Attachment0 Attachment1 Lifetime MinLength MaxLength WidthScale FaceCamera Clear",
  Highlight: "Adornee DepthMode FillTransparency OutlineTransparency",
  SurfaceAppearance: "AlphaMode EmissiveMaskContent EmissiveStrength EmissiveTint",
  SurfaceGui: "Brightness LightInfluence MaxDistance",
  ColorCorrectionEffect: "Brightness Contrast Saturation TintColor",
  ColorGradingEffect: "TonemapperPreset",
  AssetService: "CreateEditableMesh CreateEditableMeshAsync CreateMeshPartAsync CreateDataModelContentAsync",
  AnimationTrack: "GetMarkerReachedSignal",
  RunService: "PreRender",
  Debris: "AddItem",
  UnreliableRemoteEvent: "FireAllClients",
};
const base = "https://create.roblox.com/docs/reference/engine/classes/";
let missing = 0, dep = 0, total = 0, offline = 0;
for (const [cls, members] of Object.entries(APIS)) {
  let text;
  try {
    const r = await fetch(base + cls + ".md", { signal: AbortSignal.timeout(30000) });
    if (!r.ok) throw new Error("HTTP " + r.status);
    text = await r.text();
  } catch (e) { console.log(`SEM ACESSO  ${cls}: ${e.message}`); offline++; continue; }
  const date = text.match(/last_updated:\s*(\S+)/)?.[1] ?? "?";
  for (const m of members.split(" ")) {
    total++;
    const i = text.search(new RegExp(`^### (Property|Method|Event): ${cls}[.:]${m}\\b`, "m"));
    if (i < 0) { console.log(`AUSENTE     ${cls}.${m}`); missing++; continue; }
    const next = text.slice(i + 4).search(/^#{2,3} /m);
    const block = text.slice(i, next < 0 ? undefined : i + 4 + next);
    if (/> \*\*Deprecated|"deprecated": true/.test(block)) { console.log(`OBSOLETO    ${cls}.${m}`); dep++; }
  }
  console.log(`lido        ${cls} (doc ${date})`);
}
console.log(`\n${total} membros conferidos; ausentes=${missing} obsoletos=${dep} classes sem acesso=${offline}`);
process.exit(missing || dep ? 1 : offline ? 2 : 0);
