// Compare two macOS snapshots from data/versions/ and write data/changes/<to>.json
// plus a readable reports/<from>-to-<to>.md.
// Run: node scripts/diff.mjs                 (the two newest snapshots, by semantic version)
//      node scripts/diff.mjs 27.2.1 27.3     (explicit pair)
//      node scripts/diff.mjs --dir <path>    (use <path>/data and <path>/reports instead of this repo)
import { readdirSync, readFileSync, writeFileSync, mkdirSync, existsSync } from "node:fs";
import { gunzipSync } from "node:zlib";
import { join, dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const CAP = 50;
const cmp = (a, b) => (a < b ? -1 : a > b ? 1 : 0);
const semver = (v) => v.split(/[.-]/).map((p) => (/^\d+$/.test(p) ? Number(p) : 0));
const cmpVersion = (a, b) => {
  const x = semver(a), y = semver(b);
  for (let i = 0; i < Math.max(x.length, y.length); i++) if ((x[i] ?? 0) !== (y[i] ?? 0)) return (x[i] ?? 0) - (y[i] ?? 0);
  return 0;
};
const minus = (a, b) => { const s = new Set(b); return a.filter((x) => !s.has(x)).sort(cmp); };

export function diffSnapshots(from, to) {
  const A = from.frameworks, B = to.frameworks;
  const names = (o) => Object.keys(o);
  const fw = {
    added: minus(names(B), names(A)),
    removed: minus(names(A), names(B)),
    stoppedLoading: [], startedLoading: [],
  };
  const changed = {};
  const totals = { frameworksAdded: fw.added.length, frameworksRemoved: fw.removed.length, classesAdded: 0, classesRemoved: 0, methodsAdded: 0, methodsRemoved: 0, functionsAdded: 0, functionsRemoved: 0, swiftTypesAdded: 0, swiftTypesRemoved: 0 };
  for (const name of names(B).filter((n) => n in A).sort(cmp)) {
    const a = A[name], b = B[name];
    if (a.loaded && !b.loaded) fw.stoppedLoading.push(name);
    if (!a.loaded && b.loaded) fw.startedLoading.push(name);
    const e = {};
    const set = (k, v) => { if (Array.isArray(v) ? v.length : Object.keys(v).length) e[k] = v; };
    const classesAdded = minus(names(b.classes), names(a.classes));
    const classesRemoved = minus(names(a.classes), names(b.classes));
    const methodsAdded = {}, methodsRemoved = {};
    for (const c of names(b.classes).filter((c) => c in a.classes).sort(cmp)) {
      const add = minus(b.classes[c], a.classes[c]), rem = minus(a.classes[c], b.classes[c]);
      if (add.length) { methodsAdded[c] = add; totals.methodsAdded += add.length; }
      if (rem.length) { methodsRemoved[c] = rem; totals.methodsRemoved += rem.length; }
    }
    const functionsAdded = minus(b.functions, a.functions), functionsRemoved = minus(a.functions, b.functions);
    const swiftTypesAdded = minus(names(b.swift), names(a.swift)), swiftTypesRemoved = minus(names(a.swift), names(b.swift));
    set("classesAdded", classesAdded); set("classesRemoved", classesRemoved);
    set("methodsAdded", methodsAdded); set("methodsRemoved", methodsRemoved);
    set("functionsAdded", functionsAdded); set("functionsRemoved", functionsRemoved);
    set("swiftTypesAdded", swiftTypesAdded); set("swiftTypesRemoved", swiftTypesRemoved);
    totals.classesAdded += classesAdded.length; totals.classesRemoved += classesRemoved.length;
    totals.functionsAdded += functionsAdded.length; totals.functionsRemoved += functionsRemoved.length;
    totals.swiftTypesAdded += swiftTypesAdded.length; totals.swiftTypesRemoved += swiftTypesRemoved.length;
    if (Object.keys(e).length) changed[name] = e;
  }
  return { from: from.os, to: to.os, frameworks: fw, changed, totals };
}

const size = (e) => Object.values(e).reduce((n, v) => n + (Array.isArray(v) ? v.length : Object.values(v).reduce((m, l) => m + l.length, 0)), 0);
const list = (items, fmt = (x) => `\`${x}\``) => {
  const shown = items.slice(0, CAP).map((x) => `- ${fmt(x)}`);
  if (items.length > CAP) shown.push(`- …and ${items.length - CAP} more`);
  return shown.join("\n");
};

export function renderReport(r) {
  const t = r.totals, out = [];
  out.push(`# macOS ${r.from.version} (${r.from.build}) → ${r.to.version} (${r.to.build})`, "");
  out.push("| | Added | Removed |", "| --- | ---: | ---: |");
  out.push(`| Frameworks | ${t.frameworksAdded} | ${t.frameworksRemoved} |`);
  out.push(`| Classes | ${t.classesAdded} | ${t.classesRemoved} |`);
  out.push(`| Methods and properties (in existing classes) | ${t.methodsAdded} | ${t.methodsRemoved} |`);
  out.push(`| Functions | ${t.functionsAdded} | ${t.functionsRemoved} |`);
  out.push(`| Swift types | ${t.swiftTypesAdded} | ${t.swiftTypesRemoved} |`, "");
  out.push("Class, function and Swift type counts cover frameworks present in both versions; added and removed frameworks are listed whole.", "");
  for (const [title, key] of [["Frameworks added", "added"], ["Frameworks removed", "removed"], ["Stopped loading", "stoppedLoading"], ["Started loading", "startedLoading"]]) {
    const items = r.frameworks[key];
    out.push(`## ${title} (${items.length})`, "", items.length ? list(items) : "None.", "");
  }
  const names = Object.keys(r.changed).sort((a, b) => size(r.changed[b]) - size(r.changed[a]) || cmp(a, b));
  out.push(`## Changed frameworks (${names.length})`, "");
  const labels = { classesAdded: "Classes added", classesRemoved: "Classes removed", functionsAdded: "Functions added", functionsRemoved: "Functions removed", swiftTypesAdded: "Swift types added", swiftTypesRemoved: "Swift types removed" };
  for (const n of names) {
    const e = r.changed[n];
    out.push(`### ${n} (${size(e)} changes)`, "");
    for (const k of ["classesAdded", "classesRemoved", "functionsAdded", "functionsRemoved", "swiftTypesAdded", "swiftTypesRemoved"]) {
      if (e[k]) out.push(`**${labels[k]} (${e[k].length})**`, "", list(e[k]), "");
    }
    for (const [k, label] of [["methodsAdded", "Methods added"], ["methodsRemoved", "Methods removed"]]) {
      if (!e[k]) continue;
      const flat = Object.entries(e[k]).flatMap(([c, sels]) => sels.map((s) => `${c} ${s}`));
      out.push(`**${label} (${flat.length})**`, "", list(flat), "");
    }
  }
  return out.join("\n").replace(/\n+$/, "\n");
}

function main() {
  const args = process.argv.slice(2);
  let root = join(dirname(fileURLToPath(import.meta.url)), "..");
  const i = args.indexOf("--dir");
  if (i >= 0) { root = resolve(args[i + 1]); args.splice(i, 2); }
  const dir = join(root, "data/versions");
  const all = existsSync(dir) ? readdirSync(dir).filter((f) => f.endsWith(".json.gz")).map((f) => f.slice(0, -8)).sort(cmpVersion) : [];
  let pair;
  if (args.length === 2) pair = args;
  else if (args.length === 0) {
    if (all.length < 2) { console.log(`Only ${all.length} snapshot${all.length === 1 ? "" : "s"} in ${dir}${all.length ? ` (${all[0]})` : ""}; need two to diff. Run \`npm run extract\` on a new macOS version.`); return; }
    pair = all.slice(-2);
  } else { console.error("usage: node scripts/diff.mjs [from to] [--dir path]"); process.exit(1); }
  const load = (v) => {
    const f = join(dir, `${v}.json.gz`);
    if (!existsSync(f)) { console.error(`no snapshot ${f}`); process.exit(1); }
    return JSON.parse(gunzipSync(readFileSync(f)));
  };
  const from = load(pair[0]), to = load(pair[1]);
  const result = diffSnapshots(from, to);
  mkdirSync(join(root, "data/changes"), { recursive: true });
  mkdirSync(join(root, "reports"), { recursive: true });
  const jsonPath = join(root, "data/changes", `${to.os.version}.json`);
  const mdPath = join(root, "reports", `${from.os.version}-to-${to.os.version}.md`);
  writeFileSync(jsonPath, JSON.stringify(result, null, 1) + "\n");
  writeFileSync(mdPath, renderReport(result));
  const t = result.totals;
  console.log(`macOS ${from.os.version} -> ${to.os.version}`);
  console.log(`  frameworks: +${t.frameworksAdded} -${t.frameworksRemoved}, stopped loading ${result.frameworks.stoppedLoading.length}, started loading ${result.frameworks.startedLoading.length}`);
  console.log(`  classes +${t.classesAdded} -${t.classesRemoved}, methods +${t.methodsAdded} -${t.methodsRemoved}, functions +${t.functionsAdded} -${t.functionsRemoved}, swift types +${t.swiftTypesAdded} -${t.swiftTypesRemoved}`);
  console.log(`  ${Object.keys(result.changed).length} frameworks changed`);
  console.log(`  wrote ${jsonPath}\n  wrote ${mdPath}`);
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
