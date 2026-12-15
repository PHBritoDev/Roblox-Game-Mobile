#!/usr/bin/env node
// Valida a estrutura da Skill para Claude Code e Codex. Nao altera nada.
// Uso: node .claude/skills/vfx-master/scripts/validate-skill.mjs
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
const skill = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const root = path.resolve(skill, "../../..");
const loader = path.join(root, ".agents/skills/vfx-master");
let bad = 0;
const check = (ok, msg) => { console.log((ok ? "ok     " : "FALHA  ") + msg); if (!ok) bad++; };
const read = (f) => fs.readFileSync(f, "utf8").replace(/\r\n/g, "\n");
const SPEC = new Set(["name", "description", "license", "compatibility", "metadata", "allowed-tools"]);

function front(dir, label) {
  const f = path.join(dir, "SKILL.md");
  check(fs.existsSync(f), `${label}: SKILL.md existe`);
  if (!fs.existsSync(f)) return null;
  const s = read(f);
  const m = s.match(/^---\n([\s\S]*?)\n---\n/);
  check(!!m, `${label}: cabecalho YAML`);
  if (!m) return null;
  const keys = [...m[1].matchAll(/^([\w-]+):/gm)].map((x) => x[1]);
  check(keys.every((k) => SPEC.has(k)), `${label}: somente campos da especificacao (${keys.join(", ")})`);
  const name = m[1].match(/^name:\s*(.+)$/m)?.[1].trim();
  const desc = m[1].match(/^description:\s*(.+)$/m)?.[1].trim() ?? "";
  check(name === path.basename(dir) && /^[a-z0-9]+(-[a-z0-9]+)*$/.test(name) && name.length <= 64, `${label}: nome valido e igual a pasta (${name})`);
  check(desc.length > 0 && desc.length <= 1024, `${label}: descricao com ${desc.length}/1024 caracteres`);
  check(!/: /.test(desc) || /^["']/.test(desc), `${label}: descricao sem ':' que quebre o YAML`);
  check(s.split("\n").length < 500, `${label}: menos de 500 linhas (${s.split("\n").length})`);
  return { s, version: m[1].match(/version:\s*"?([\d.]+)/)?.[1] };
}
const main = front(skill, "Claude");
const cx = front(loader, "Codex");

const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]);
const all = walk(skill);
const rel = (f) => path.relative(skill, f).replace(/\\/g, "/");
// caminhos citados entre crases precisam existir (na skill ou no repositorio)
for (const f of [...all, ...walk(loader)].filter((x) => x.endsWith(".md"))) {
  const gone = [];
  for (const m of read(f).matchAll(/`((?:\.claude|\.agents|references|scripts|examples|templates|src|docs|tools|assets)\/[\w./-]+\.\w+)`/g)) {
    if (![skill, root].some((b) => fs.existsSync(path.join(b, m[1])))) gone.push(m[1]);
  }
  for (const m of read(f).replace(/```[\s\S]*?```/g, "").matchAll(/\]\((?!https?:|#)([^)]+)\)/g)) if (!fs.existsSync(path.resolve(path.dirname(f), m[1].split("#")[0]))) gone.push(m[1]);
  check(gone.length === 0, `referencias de ${path.relative(root, f).replace(/\\/g, "/")}${gone.length ? ": " + gone.join(", ") : ""}`);
}
// citacoes S../R.. existem em sources.md
const src = read(path.join(skill, "references/sources.md"));
const known = new Set([...src.matchAll(/^\| ([SRA]\d\d) \|/gm)].map((m) => m[1]));
const cited = new Set(all.filter((f) => f.endsWith(".md")).flatMap((f) => [...read(f).matchAll(/\b([SRA]\d\d)\b/g)].map((m) => m[1])));
const orphan = [...cited].filter((c) => !known.has(c));
check(orphan.length === 0, `fontes citadas existem (${cited.size})${orphan.length ? ": faltam " + orphan.join(", ") : ""}`);
// todo arquivo de referencia e alcancavel pelo SKILL.md
const lost = all.map(rel).filter((f) => f.startsWith("references/")).filter((f) => main && !main.s.includes(f));
check(lost.length === 0, "todas as referencias sao citadas no SKILL.md" + (lost.length ? ": " + lost.join(", ") : ""));
check(!!main?.version && read(path.join(skill, "CHANGELOG.md")).includes(`## ${main.version} `), `versao ${main?.version} registrada no CHANGELOG`);
check(!!cx && cx.s.includes(".claude/skills/vfx-master/SKILL.md") && cx.s.length < 4000, "carregador do Codex aponta para a base e nao a duplica");
check(!!cx && cx.version === undefined, "carregador sem versao propria (a base e unica)");
// nada da skill entra na montagem do jogo
const projects = fs.readdirSync(root).filter((f) => f.endsWith(".project.json"));
check(projects.every((p) => !/\.claude|\.agents/.test(read(path.join(root, p)))), `fora da montagem do jogo (${projects.length} projetos Rojo)`);
console.log(bad ? `\n${bad} falha(s)` : "\nEstrutura valida");
process.exit(bad ? 1 : 0);
