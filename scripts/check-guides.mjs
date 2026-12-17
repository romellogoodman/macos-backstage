// Check that every code-formatted identifier in each guide exists in its framework's symbols.
//   node scripts/check-guides.mjs            # all guides
//   node scripts/check-guides.mjs SkyLight   # just these
// Prints unknown identifiers per guide. Public API names (NS…, CG…, CF…) and short literals are
// ignored; review what's left by hand, since a value like `TagColor` can be legitimate.
import { readFileSync, readdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const only = process.argv.slice(2);
const PUBLIC = /^(NS|CG|CF|CA|UI|AX|dispatch_|objc_|kCF|kCG|IOKit|dlopen|dlsym|swift|clang|npm|sudo|sw_vers|sysctl|plutil|defaults|open|xattr)/;

let problems = 0;
for (const file of readdirSync(join(ROOT, "guides")).filter((f) => f.endsWith(".md")).sort()) {
  const name = file.slice(0, -3);
  if (only.length && !only.includes(name)) continue;
  const src = readFileSync(join(ROOT, "guides", file), "utf8");
  const fw = src.match(/^framework:\s*(\S+)/m)?.[1] ?? name;
  const d = JSON.parse(readFileSync(join(ROOT, "data/frameworks", `${fw}.json`), "utf8"));
  const known = new Set([fw, d.bundleId, ...d.functions, ...d.linked]);
  for (const c of d.classes) {
    known.add(c.name);
    for (const [sel] of [...c.instanceMethods, ...c.classMethods]) known.add(sel);
    for (const [p] of c.properties) known.add(p);
  }
  for (const t of d.swift) {
    known.add(t.name);
    for (const m of t.members) known.add(m);
  }
  const all = [...known].filter(Boolean);
  const body = src.replace(/^---[\s\S]*?---/, "").replace(/```[\s\S]*?```/g, "");
  const unknown = new Set();
  for (const [, token] of body.matchAll(/`([^`\n]+)`/g)) {
    // the identifier core: strip +/-/[ and cut at the first space, '(' or '.'
    const core = token.replace(/^[+\-\[\s]+/, "").split(/[\s(.]/)[0].replace(/[;,]$/, "");
    if (!/^[A-Za-z_][\w:]*\*?$/.test(core) || core.length < 4 || PUBLIC.test(core)) continue;
    // Only API-shaped names: a selector (colon), an underscore, or camel case. Plain words are prose.
    if (!/[:_]/.test(core) && (core.match(/[A-Z]/g) ?? []).length < 2) continue;
    const ok = core.endsWith("*")
      ? all.some((k) => k.startsWith(core.slice(0, -1)))
      : known.has(core) || all.some((k) => k.startsWith(core + ":") || k.endsWith(core)); // suffix: e.g. a constant family
    if (!ok) unknown.add(core);
  }
  if (unknown.size) {
    problems += unknown.size;
    console.log(`${name}: ${[...unknown].join(", ")}`);
  }
}
console.log(problems ? `${problems} identifier(s) to review` : "every identifier found");
