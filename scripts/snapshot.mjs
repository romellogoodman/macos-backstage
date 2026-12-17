// Write data/versions/<os.version>.json.gz: a compact, sorted name-only snapshot of
// data/frameworks/*.json, used by scripts/diff.mjs to compare macOS releases.
// Run: node scripts/snapshot.mjs   (also called at the end of `npm run extract`)
import { readdirSync, readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { gzipSync } from "node:zlib";
import { join, dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const cmp = (a, b) => (a < b ? -1 : a > b ? 1 : 0);
const sortedObject = (entries) => Object.fromEntries(entries.sort(([a], [b]) => cmp(a, b)));

export function buildSnapshot(root = ROOT) {
  const os = JSON.parse(readFileSync(join(root, "data/os.json"), "utf8"));
  const dir = join(root, "data/frameworks");
  const frameworks = [];
  for (const file of readdirSync(dir).filter((f) => f.endsWith(".json"))) {
    const d = JSON.parse(readFileSync(join(dir, file), "utf8"));
    const classes = new Map();
    for (const c of d.classes ?? []) {
      const set = classes.get(c.name) ?? new Set();
      for (const [sel] of c.classMethods ?? []) set.add("+" + sel);
      for (const [sel] of c.instanceMethods ?? []) set.add("-" + sel);
      for (const [prop] of c.properties ?? []) set.add("@" + prop);
      classes.set(c.name, set);
    }
    const swift = new Map();
    for (const t of d.swift ?? []) {
      const set = swift.get(t.name) ?? new Set();
      for (const m of t.members) set.add(m);
      swift.set(t.name, set);
    }
    const list = (set) => [...set].sort(cmp);
    frameworks.push([d.name, {
      classes: sortedObject([...classes].map(([n, s]) => [n, list(s)])),
      functions: list(new Set(d.functions ?? [])),
      loaded: !!d.loaded,
      swift: sortedObject([...swift].map(([n, s]) => [n, list(s)])),
    }]);
  }
  return { frameworks: sortedObject(frameworks), os: { build: os.build, version: os.version } };
}

export function writeSnapshot(root = ROOT) {
  const snap = buildSnapshot(root);
  const outDir = join(root, "data/versions");
  mkdirSync(outDir, { recursive: true });
  const out = join(outDir, `${snap.os.version}.json.gz`);
  const gz = gzipSync(JSON.stringify(snap), { level: 9 });
  writeFileSync(out, gz);
  return { path: out, bytes: gz.length, frameworks: Object.keys(snap.frameworks).length, version: snap.os.version };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const r = writeSnapshot(process.env.BACKSTAGE_DIR ? resolve(process.env.BACKSTAGE_DIR) : ROOT);
  console.log(`snapshot ${r.version}: ${r.frameworks} frameworks, ${(r.bytes / 1e6).toFixed(2)} MB -> ${r.path}`);
}
