// Shrink data/raw/*.json (local only, ~280 MB) into data/frameworks/*.json (committed).
// Keeps every C function, every Objective-C class with its methods and properties, and
// the Swift types with their member names. Drops Swift metadata symbols, thunks and closures.
import { readdirSync, readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const RAW = join(ROOT, "data/raw");
const OUT = join(ROOT, "data/frameworks");
mkdirSync(OUT, { recursive: true });

const NOISE = /^(closure #|partial apply|reabstraction thunk|merged |outlined |implicit closure|thunk for|function signature specialization|generic specialization|key path|lazy protocol witness|associated type|base conformance|default argument|variable initialization expression|one-time initialization|unsafeMutableAddressor|globalinit|objective-c|@objc|dispatch thunk|async function pointer|method descriptor|method lookup|protocol witness|protocol requirements|protocol conformance|property descriptor|type metadata|nominal type descriptor|class metadata|metaclass|enum case|ObjC metadata|full type metadata|value witness|static |__C\.)/i;

function swiftTypes(symbols) {
  const types = new Map();
  const kind = (n, k) => {
    const t = types.get(n) ?? { name: n, kind: "type", members: new Set() };
    if (k && t.kind === "type") t.kind = k;
    types.set(n, t);
    return t;
  };
  for (const s of symbols) {
    let m;
    if ((m = s.match(/^nominal type descriptor for (.+)$/))) kind(m[1]);
    else if ((m = s.match(/^protocol descriptor for (.+)$/))) kind(m[1], "protocol");
    else if ((m = s.match(/^class metadata base offset for (.+)$/))) kind(m[1], "class");
    else if ((m = s.match(/^enum case for (.+)\.([^.(]+)\(/))) kind(m[1], "enum").members.add(`case ${m[2]}`);
  }
  const names = [...types.keys()].sort((a, b) => b.length - a.length);
  for (const s of symbols) {
    if (NOISE.test(s) || s.includes(" in ") || s.includes(" of ") || s.includes(" for ")) continue;
    // "Type.member…" — find the longest known type that prefixes this symbol.
    const owner = names.find((n) => s.startsWith(n + "."));
    let member = owner ? s.slice(owner.length + 1) : s;
    member = member.replace(/\.(getter|setter|modify|read|unsafeAddressor|init|didset|willset)$/, "");
    if (!member || (member.includes(".") && !member.includes("(")) || /^(__allocating_init|__deallocating_deinit|deinit)\b/.test(member)) continue;
    if (owner) types.get(owner).members.add(member);
    else kind("(global)").members.add(member);
  }
  return [...types.values()]
    .map((t) => ({ name: t.name, kind: t.kind, members: [...t.members].sort() }))
    .sort((a, b) => a.name.localeCompare(b.name));
}

// Swift classes show up in the ObjC runtime under mangled names (_TtC9Calculate…); demangle them all in one pass.
const files = readdirSync(RAW).filter((f) => f.endsWith(".json")).sort();
const mangled = new Set();
const raws = new Map();
for (const file of files) {
  const d = JSON.parse(readFileSync(join(RAW, file), "utf8"));
  raws.set(file, d);
  for (const c of d.classes) {
    if (c.name.startsWith("_Tt")) mangled.add(c.name);
    if (c.super?.startsWith("_Tt")) mangled.add(c.super);
  }
  for (const n of d.objcExportedClasses) if (n.startsWith("_Tt")) mangled.add(n);
}
const mangledList = [...mangled];
const demangledList = execFileSync("xcrun", ["swift-demangle", "--compact"], { input: mangledList.join("\n"), encoding: "utf8", maxBuffer: 256 << 20 }).split("\n");
const pretty = new Map(mangledList.map((m, i) => [m, demangledList[i] || m]));
const nice = (n) => (n && pretty.get(n)) || n;

let total = 0;
const index = [];
for (const file of files) {
  const d = raws.get(file);
  const classes = d.classes.map((c) => ({
    name: nice(c.name),
    super: nice(c.super),
    protocols: c.protocols,
    properties: c.properties,
    instanceMethods: c.instanceMethods.filter(([sel]) => !sel.startsWith(".cxx_")),
    classMethods: c.classMethods.filter(([sel]) => !sel.startsWith(".cxx_")),
  }));
  // Classes the binary exports but the runtime didn't list (framework failed to load).
  const seen = new Set(classes.map((c) => c.name));
  for (const n of d.objcExportedClasses.map(nice)) if (!seen.has(n)) classes.push({ name: n, super: null, protocols: [], properties: [], instanceMethods: [], classMethods: [] });
  classes.sort((a, b) => a.name.localeCompare(b.name));
  const swift = swiftTypes(d.swift);
  const rec = {
    name: d.name,
    bundleId: d.bundleId,
    version: d.version,
    hasBinary: d.hasBinary,
    loaded: d.loaded,
    loadError: d.loaded ? null : (d.loadError || "").replace(/^dlopen failed: /, "").replace(/\(.*$/s, "").trim().slice(0, 160) || "failed to load",
    linked: [...new Set(d.linked)].sort(),
    counts: {
      classes: classes.length,
      methods: classes.reduce((n, c) => n + c.instanceMethods.length + c.classMethods.length, 0),
      functions: d.functions.length,
      swiftTypes: swift.filter((t) => t.name !== "(global)").length,
    },
    functions: d.functions,
    classes,
    swift,
  };
  const json = JSON.stringify(rec);
  total += json.length;
  writeFileSync(join(OUT, file), json);
  index.push({ name: rec.name, bundleId: rec.bundleId, loaded: rec.loaded, hasBinary: rec.hasBinary, counts: rec.counts });
}
writeFileSync(join(ROOT, "data/index.json"), JSON.stringify(index, null, 0));
// Record which macOS the data came from; the snapshot, diff and site all read it.
const sw = (flag) => execFileSync("sw_vers", [flag], { encoding: "utf8" }).trim();
writeFileSync(join(ROOT, "data/os.json"), JSON.stringify({ name: "macOS", version: sw("-productVersion"), build: sw("-buildVersion") }) + "\n");
console.log(`${index.length} frameworks, ${(total / 1e6).toFixed(1)} MB compact`);

const { writeSnapshot } = await import("../scripts/snapshot.mjs");
const snap = writeSnapshot(ROOT);
console.log(`snapshot ${snap.version}: ${(snap.bytes / 1e6).toFixed(2)} MB -> data/versions/${snap.version}.json.gz`);
