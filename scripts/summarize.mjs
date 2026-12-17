// Write one-line descriptions + tags for frameworks that don't have them yet, with Haiku via the `claude` CLI.
//   node scripts/summarize.mjs                       # frameworks with no entry in data/summaries/*.jsonl
//   node scripts/summarize.mjs --changed             # ...plus substantially changed ones from the newest data/changes/*.json
//   node scripts/summarize.mjs --only A,B            # exactly these
//   node scripts/summarize.mjs --dry-run             # list what would run and show the first prompt; calls nothing
//   node scripts/summarize.mjs --out <path>          # default data/summaries/<os.version>.jsonl (append; same name is replaced)
// Every name in backticks in a summary is checked against the framework's real symbols;
// unknown ones are retried once, then un-backticked and the entry is marked confidence "low".
import { readFileSync, writeFileSync, readdirSync, existsSync, mkdirSync } from "node:fs";
import { join, dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { spawn } from "node:child_process";
import { tmpdir } from "node:os";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const BATCH = 20, RETRY_BATCH = 5, CONCURRENCY = 4, MODEL = "haiku";
const AREAS = ["ai-ml", "siri-intelligence", "media-audio", "graphics-display", "windows-ui", "input-accessibility", "system-services", "networking-wireless", "devices-continuity", "security-privacy", "cloud-sync", "apps-internal", "communication", "health-fitness", "location-maps", "commerce-wallet", "files-storage", "home-devices", "developer-diagnostics", "other"];
const USABILITY = ["callable", "entitled", "internal", "unknown"];
const CONFIDENCE = ["high", "medium", "low"];

const PROMPT = `You are labeling macOS private frameworks for a public reference site. Below are sections, each starting "## <FrameworkName>", listing real names pulled from the binary. There are no docs; infer purpose ONLY from these names. For EVERY framework output exactly one JSON object per line (JSON Lines, nothing else) with fields: name (exact), summary (1–2 plain sentences, max ~45 words, grounded in specific names you saw — mention one or two real class/function names in backticks; no hype; if too thin say 'Too few symbols to tell; the name suggests …'), area (exactly one of: ${AREAS.join(", ")}), usability (callable | entitled | internal | unknown — callable = a third-party app or CLI could plausibly load it and get something useful without special Apple entitlements; entitled = work done by an Apple daemon over XPC or clearly needs private entitlements; internal = UI/plumbing for one Apple app or daemon), confidence (high | medium | low). Never invent names that aren't in the input.`;

// ---------- args ----------
const argv = process.argv.slice(2);
const flag = (n) => argv.includes(n);
const opt = (n) => { const i = argv.indexOf(n); return i >= 0 ? argv[i + 1] : null; };
const OS = JSON.parse(readFileSync(join(ROOT, "data/os.json"), "utf8"));
const OUT = resolve(opt("--out") ?? join(ROOT, "data/summaries", `${OS.version}.jsonl`));
const DRY = flag("--dry-run");

// ---------- data ----------
const index = JSON.parse(readFileSync(join(ROOT, "data/index.json"), "utf8"));
const loadFw = (name) => JSON.parse(readFileSync(join(ROOT, "data/frameworks", `${name}.json`), "utf8"));
const readLines = (p) => (existsSync(p) ? readFileSync(p, "utf8").split("\n").filter(Boolean) : []);
const sumDir = join(ROOT, "data/summaries");
const have = new Set();
for (const f of readdirSync(sumDir).filter((f) => f.endsWith(".jsonl")))
  for (const l of readLines(join(sumDir, f))) { try { have.add(JSON.parse(l).name); } catch {} }

// ---------- selection ----------
function substantial(name, ch) {
  const n = (k) => (ch[k] ?? []).length;
  const delta = n("classesAdded") + n("classesRemoved") + n("functionsAdded") + n("functionsRemoved") + n("swiftTypesAdded") + n("swiftTypesRemoved");
  if (delta >= 10) return true;
  const c = index.find((x) => x.name === name)?.counts;
  const total = c ? c.classes + c.functions + c.swiftTypes : 0;
  return total > 0 && delta >= 0.2 * total;
}
let names;
if (opt("--only")) names = opt("--only").split(",").map((s) => s.trim()).filter(Boolean);
else {
  const set = new Set(index.map((f) => f.name).filter((n) => !have.has(n)));
  if (flag("--changed")) {
    const dir = join(ROOT, "data/changes");
    const files = existsSync(dir) ? readdirSync(dir).filter((f) => f.endsWith(".json")).sort() : [];
    if (!files.length) console.log("no data/changes/*.json; doing the default selection only");
    else {
      const newest = files.at(-1);
      const ch = JSON.parse(readFileSync(join(dir, newest), "utf8"));
      let n = 0;
      for (const [name, c] of Object.entries(ch.changed ?? {}))
        if (index.some((x) => x.name === name) && substantial(name, c)) { set.add(name); n++; }
      console.log(`${newest}: ${n} substantially changed frameworks`);
    }
  }
  names = [...set];
}
const missing = names.filter((n) => !existsSync(join(ROOT, "data/frameworks", `${n}.json`)));
if (missing.length) { console.error(`no data/frameworks file for: ${missing.join(", ")}`); process.exit(1); }

// ---------- digest ----------
const list = (a, n) => a.slice(0, n).join(", ") + (a.length > n ? " …" : "");
function digest(fw) {
  const c = fw.counts;
  const sw = fw.swift.map((t) => t.name).filter((n) => n !== "(global)");
  const sample = [];
  for (const k of fw.classes) {
    for (const [sel] of k.instanceMethods.slice(0, 3)) sample.push(`${k.name} ${sel}`);
    if (sample.length >= 15) break;
  }
  return [
    `## ${fw.name}`,
    `bundle: ${fw.bundleId ?? "-"} | loads: ${fw.loaded} | classes ${c.classes}, methods ${c.methods}, C functions ${c.functions}, Swift types ${c.swiftTypes}`,
    `links: ${fw.linked.slice(0, 12).join(", ")}${fw.linked.length > 12 ? ` …(+${fw.linked.length - 12})` : ""}`,
    `classes: ${list(fw.classes.map((k) => k.name), 40)}`,
    `functions: ${list(fw.functions, 40)}`,
    `swift types: ${list(sw, 30)}`,
    `sample methods: ${sample.slice(0, 15).join("; ")}`,
  ].join("\n");
}
const buildPrompt = (fws) => `${PROMPT}\n\n${fws.map(digest).join("\n\n")}\n`;

// ---------- validation ----------
// identifier core: strip leading +/-/[, cut at first '.', '(' or whitespace
const core = (s) => s.replace(/^[+\-\[\s]+/, "").split(/[.(\s\]]/)[0];
function knownNames(fw) {
  const raw = new Set([fw.name, fw.bundleId ?? "", ...fw.linked, ...fw.functions]);
  for (const k of fw.classes) {
    raw.add(k.name);
    for (const [n] of k.properties) raw.add(n);
    for (const [sel] of k.instanceMethods) raw.add(sel);
    for (const [sel] of k.classMethods) raw.add(sel);
  }
  for (const t of fw.swift) { raw.add(t.name); for (const m of t.members) raw.add(m); }
  const out = new Set();
  for (const r of raw) {
    if (!r) continue;
    out.add(core(r));
    for (const seg of r.split(".")) { out.add(core(seg)); out.add(core(seg.replace(/<[^>]*>/g, ""))); }
  }
  for (const n of [...out]) if (n.endsWith(":")) out.add(n.slice(0, -1));
  out.delete("");
  return out;
}
function unknownTokens(summary, known) {
  const bad = [];
  for (const [, tok] of summary.matchAll(/`([^`]+)`/g)) {
    const t = tok.trim();
    let ok;
    if (t.endsWith("*")) { const p = core(t.slice(0, -1)); ok = [...known].some((n) => n.startsWith(p)); }
    else { const c = core(t); ok = known.has(c) || known.has(c.replace(/:$/, "")) || known.has(c + ":"); }
    if (!ok) bad.push(tok);
  }
  return bad;
}
function checkEntry(e, fw) {
  if (!e || typeof e !== "object") return "not an object";
  if (typeof e.summary !== "string" || !e.summary.trim()) return "empty summary";
  if (!AREAS.includes(e.area)) return `bad area ${e.area}`;
  if (!USABILITY.includes(e.usability)) return `bad usability ${e.usability}`;
  if (!CONFIDENCE.includes(e.confidence)) return `bad confidence ${e.confidence}`;
  return null;
}

// ---------- model ----------
function callClaude(prompt) {
  return new Promise((res, rej) => {
    const p = spawn("claude", ["-p", "--model", MODEL, "--output-format", "json", "--no-session-persistence", "--tools", "", "--disable-slash-commands"],
      { cwd: tmpdir(), stdio: ["pipe", "pipe", "pipe"] });
    let out = "", err = "";
    p.stdout.on("data", (d) => (out += d));
    p.stderr.on("data", (d) => (err += d));
    p.on("error", rej);
    p.on("close", (code) => {
      if (code !== 0) return rej(new Error(`claude exited ${code}: ${(err || out).slice(0, 500)}`));
      try {
        const j = JSON.parse(out);
        if (j.is_error) return rej(new Error(`claude error: ${String(j.result).slice(0, 500)}`));
        res(String(j.result ?? ""));
      } catch (e) { rej(new Error(`bad JSON from claude: ${out.slice(0, 300)}`)); }
    });
    p.stdin.end(prompt);
  });
}

// Summarize one batch; returns { good: Map(name -> entry), bad: Map(name -> reason) }
async function runBatch(fws) {
  const byName = new Map(fws.map((f) => [f.name, f]));
  const good = new Map(), bad = new Map();
  let text = "";
  try { text = await callClaude(buildPrompt(fws)); } catch (e) { console.error(`  call failed: ${e.message}`); }
  for (const line of text.split("\n")) {
    const l = line.trim();
    if (!l.startsWith("{")) continue;
    let e;
    try { e = JSON.parse(l); } catch { continue; }
    const fw = byName.get(e?.name);
    if (!fw || good.has(fw.name)) continue;
    const why = checkEntry(e, fw);
    if (why) { bad.set(fw.name, why); continue; }
    const unk = unknownTokens(e.summary, knownNames(fw));
    const entry = { name: e.name, summary: e.summary.trim(), area: e.area, usability: e.usability, confidence: e.confidence };
    if (unk.length) bad.set(fw.name, `unknown names: ${unk.join(", ")}`), (entry._unk = unk);
    good.set(fw.name, entry);
  }
  for (const f of fws) if (!good.has(f.name) && !bad.has(f.name)) bad.set(f.name, "missing");
  return { good, bad };
}

async function pool(tasks, n) {
  const results = new Array(tasks.length);
  let i = 0;
  await Promise.all(Array.from({ length: Math.min(n, tasks.length) }, async () => {
    while (i < tasks.length) { const k = i++; results[k] = await tasks[k](); }
  }));
  return results;
}
const chunk = (a, n) => Array.from({ length: Math.ceil(a.length / n) }, (_, i) => a.slice(i * n, i * n + n));

// ---------- main ----------
console.log(`${names.length} frameworks to summarize → ${OUT}`);
if (!names.length) process.exit(0);
const fws = names.map(loadFw);
if (DRY) {
  console.log(names.join(", "));
  console.log(`\n--- first prompt (${Math.min(BATCH, fws.length)} frameworks, ${Math.ceil(fws.length / BATCH)} call(s)) ---\n`);
  console.log(buildPrompt(fws.slice(0, BATCH)));
  process.exit(0);
}

const stats = { done: 0, retried: 0, fixed: 0, failed: [] };
const final = new Map(); // name -> { entry, unk }
const pending = [];      // first-pass problems, name -> best entry so far
const firstPass = await pool(chunk(fws, BATCH).map((b, i) => async () => {
  const r = await runBatch(b);
  console.log(`  batch ${i + 1}: ${r.good.size - [...r.bad.keys()].filter((k) => r.good.has(k)).length} clean, ${r.bad.size} to retry`);
  return r;
}), CONCURRENCY);
const fallback = new Map(); // entries with unknown tokens, kept in case the retry fails
for (const r of firstPass) {
  for (const [n, e] of r.good) {
    if (r.bad.has(n)) fallback.set(n, e); else final.set(n, e);
  }
  for (const n of r.bad.keys()) pending.push(n);
}
if (pending.length) {
  console.log(`retrying ${pending.length} in batches of ${RETRY_BATCH}`);
  stats.retried = pending.length;
  const rr = await pool(chunk(pending.map((n) => fws.find((f) => f.name === n)), RETRY_BATCH).map((b) => () => runBatch(b)), CONCURRENCY);
  for (const r of rr) {
    for (const [n, e] of r.good) {
      if (r.bad.has(n)) { if (!fallback.has(n) || e._unk.length <= (fallback.get(n)._unk ?? []).length) fallback.set(n, e); }
      else { final.set(n, e); fallback.delete(n); }
    }
  }
}
// still citing unknown names: un-backtick them, mark low
for (const [n, e] of fallback) {
  if (final.has(n)) continue;
  const fw = fws.find((f) => f.name === n);
  const unk = unknownTokens(e.summary, knownNames(fw));
  for (const t of unk) e.summary = e.summary.split("`" + t + "`").join(t);
  e.confidence = "low";
  delete e._unk;
  final.set(n, e);
  stats.fixed++;
}
for (const n of names) if (!final.has(n)) stats.failed.push(n);
for (const e of final.values()) delete e._unk;
stats.done = final.size;

// write: keep existing lines, replace same name in place, append new
mkdirSync(dirname(OUT), { recursive: true });
const lines = readLines(OUT), seen = new Set();
const merged = lines.map((l) => {
  try { const n = JSON.parse(l).name; if (final.has(n)) { seen.add(n); return JSON.stringify(final.get(n)); } } catch {}
  return l;
});
for (const [n, e] of final) if (!seen.has(n)) merged.push(JSON.stringify(e));
writeFileSync(OUT, merged.join("\n") + "\n");

console.log(`done ${stats.done}, retried ${stats.retried}, fixed ${stats.fixed} (un-backticked, confidence low), failed ${stats.failed.length}${stats.failed.length ? ": " + stats.failed.join(", ") : ""}`);
if (stats.failed.length) process.exitCode = 1;
