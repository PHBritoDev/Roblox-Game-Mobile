#!/usr/bin/env node
// Auditoria ESTATICA e somente-leitura dos efeitos do jogo. Nunca escreve em src/.
// Uso: node .claude/skills/vfx-master/scripts/audit-vfx.mjs [--ability LavaOrb] [--json] [--root <repo>]
// Conta ocorrencias no CODIGO (nao instancias em execucao): lacos multiplicam os numeros reais.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const args = process.argv.slice(2);
const opt = (n) => { const i = args.indexOf("--" + n); return i >= 0 ? args[i + 1] : null; };
const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(opt("root") ?? path.join(here, "../../../.."));
const src = path.join(root, "src");
if (!fs.existsSync(src)) { console.error("src/ nao encontrado em " + root); process.exit(2); }

const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) =>
  e.isDirectory() ? walk(path.join(d, e.name)) : e.name.endsWith(".luau") ? [path.join(d, e.name)] : []);
const strip = (s) => s.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--.*$/gm, "");

const PRIMS = {
  emitter: /\bemitter\(|Instance\.new\("ParticleEmitter"/g,
  beam: /Instance\.new\("Beam"/g,
  trail: /Instance\.new\("Trail"/g,
  luz: /\blight\(|Instance\.new\("PointLight"/g,
  highlight: /Instance\.new\("Highlight"/g,
  colorCorrection: /Instance\.new\("ColorCorrectionEffect"/g,
  lacoPorQuadro: /\bevery\(|RenderStepped:Connect|PreRender:Connect|Heartbeat:Connect|BindToRenderStep/g,
  peca: /\bpart\(/g,
  "VFXKit.impact": /\bimpact\(/g,
  "VFXKit.shockRing": /\bshockRing\(/g,
  "VFXKit.groundCrack": /\bgroundCrack\(/g,
  "VFXKit.crescent": /\bcrescent\(/g,
  "VFXKit.billboard": /\bbillboard\(/g,
  screenFlash: /\bscreenFlash\(/g,
  shake: /\bshake\(/g,
  hitStop: /\bhitStop\(/g,
  fovKick: /\bfovKick\(/g,
  som: /\bsfx\(/g,
};
const COMMON = ["VFXKit.impact", "VFXKit.shockRing", "VFXKit.groundCrack", "screenFlash", "shake", "hitStop"];
const count = (s, re) => (s.match(re) || []).length;

const files = walk(src);
const stages = [];
const global = {};
const findings = [];
for (const f of files) {
  const raw = fs.readFileSync(f, "utf8");
  const rel = path.relative(root, f).replace(/\\/g, "/");
  const clean = strip(raw);
  for (const k in PRIMS) global[k] = (global[k] || 0) + count(clean, PRIMS[k]);
  const lines = raw.split(/\r?\n/);
  const helpers = [...raw.matchAll(/^\s*local function (\w+)/gm)].map((m) => m[1])
    .filter((n) => !/^(lowQ|lowQv|gY|seg|smooth|hash|ease|near|clamp|rad|ns|cs|emitter|light|part|every|shake|sfx|tw|own|near|kill|rand|castOf|rootOf|isMe|bladeEnds|fovKick|groundY|groundInfo|setAlpha|handPos|modelPos|charPos|orbPos|goalNow|attAt|anchorHost|att$|place$|overlay|focus)/.test(n));
  lines.forEach((l, i) => {
    const at = `${rel}:${i + 1}`;
    if (/SavedQualityLevel/.test(l)) findings.push(["qualidade-por-script", at]);
    const r = l.match(/Rate = (?:if \w+ then (\d+(?:\.\d+)?) else )?(\d+)/);
    if (r && +r[2] > 100) findings.push([`rate-acima-de-100 (baixo=${r[1] ?? "-"}, alto=${r[2]})`, at]);
    if (/Shadows\s*=\s*true/.test(l)) findings.push(["luz-com-sombra", at]);
    const m = l.match(/^(\s*)FX\["([^":]+):([^"]+)"\]\s*=\s*function/);
    if (!m) return;
    let j = i;
    if (!/\bend\b\s*(--.*)?$/.test(l) || /function\([^)]*\)\s*$/.test(l)) {
      for (j = i + 1; j < lines.length; j++) if (new RegExp(`^${m[1]}end\\b`).test(lines[j])) break;
    }
    const body = strip(lines.slice(i, j + 1).join("\n"));
    const c = {};
    for (const k in PRIMS) { const n = count(body, PRIMS[k]); if (n) c[k] = n; }
    const used = helpers.filter((h) => new RegExp(`\\b${h}\\(`).test(body));
    stages.push({ ability: m[2], stage: m[3], file: rel, line: i + 1, lines: j - i + 1, c, helpers: used });
  });
}
const only = opt("ability");
const list = only ? stages.filter((s) => s.ability === only) : stages;
if (only && !list.length) { console.error("Habilidade nao encontrada: " + only + ". Existentes: " + [...new Set(stages.map((s) => s.ability))].join(", ")); process.exit(1); }

// Semelhanca de composicao: Jaccard do conjunto de primitivas+auxiliares proprios de cada habilidade
const sets = {};
for (const s of stages) {
  sets[s.ability] ??= new Set();
  Object.keys(s.c).forEach((k) => sets[s.ability].add(k));
  s.helpers.forEach((h) => sets[s.ability].add("fn:" + h));
}
const ids = Object.keys(sets);
const sim = [];
for (let a = 0; a < ids.length; a++) for (let b = a + 1; b < ids.length; b++) {
  const A = sets[ids[a]], B = sets[ids[b]];
  const inter = [...A].filter((x) => B.has(x)).length;
  sim.push([+(inter / (A.size + B.size - inter)).toFixed(2), ids[a], ids[b]]);
}
sim.sort((x, y) => y[0] - x[0]);
const formula = ids.map((id) => {
  const hit = COMMON.filter((k) => sets[id].has(k));
  return [id, hit.length, hit.map((h) => h.replace("VFXKit.", "")).join("+"), [...sets[id]].filter((x) => x.startsWith("fn:")).length];
}).sort((a, b) => b[1] - a[1]);

if (args.includes("--json")) { console.log(JSON.stringify({ stages: list, global, findings, similarity: sim, formula }, null, 1)); process.exit(0); }
const fmt = (c) => Object.entries(c).map(([k, v]) => `${k.replace("VFXKit.", "")}:${v}`).join(" ");
console.log(`# Auditoria VFX (estatica) — ${ids.length} habilidades, ${stages.length} etapas, ${files.length} arquivos .luau\n`);
for (const s of list) console.log(`${s.ability}:${s.stage}  [${s.file}:${s.line}, ${s.lines} linhas]\n    ${fmt(s.c) || "(sem primitivas)"}${s.helpers.length ? "\n    auxiliares: " + s.helpers.join(", ") : ""}`);
if (!only) {
  console.log("\n## Total no codigo\n" + fmt(global));
  console.log("\n## Formula comum (quantas das 6 primitivas genericas cada habilidade usa | auxiliares proprios)");
  formula.forEach(([id, n, w, h]) => console.log(`${n}/6  ${id.padEnd(24)} ${w}  | ${h}`));
  console.log("\n## Pares com composicao mais parecida (Jaccard, 1 = mesmas primitivas)");
  sim.slice(0, 10).forEach((x) => console.log(x.join("  ")));
  console.log("\n## Pontos de atencao");
  findings.forEach((x) => console.log(x.join("  ")));
}
