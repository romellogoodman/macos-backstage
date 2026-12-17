// Extract the public surface of every framework in /System/Library/PrivateFrameworks.
// Writes one JSON file per framework to data/raw/<Name>.json.
//
//   node extract/extract.mjs            # all frameworks
//   node extract/extract.mjs SkyLight   # just these
//
// Needs macOS with Xcode command line tools (clang, dyld_info, swift demangle).
import { execFile, execFileSync } from "node:child_process";
import { existsSync, mkdirSync, readdirSync, writeFileSync, realpathSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { promisify } from "node:util";
import os from "node:os";

const run = promisify(execFile);
const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const FW_DIR = "/System/Library/PrivateFrameworks";
const OUT = join(ROOT, "data/raw");
const DUMP = join(os.tmpdir(), "backstage-dump");
mkdirSync(OUT, { recursive: true });

execFileSync("clang", ["-fobjc-arc", "-framework", "Foundation", "-o", DUMP, join(ROOT, "extract/dump.m")]);

const only = process.argv.slice(2);
const names = (only.length ? only : readdirSync(FW_DIR).filter((f) => f.endsWith(".framework")).map((f) => f.slice(0, -10))).sort();

function binaryPath(name) {
  for (const p of [join(FW_DIR, `${name}.framework`, name), join(FW_DIR, `${name}.framework/Versions/A`, name)]) {
    if (existsSync(p)) return p;
  }
  // The binary lives in the dyld shared cache; the path still works for dlopen even if no file exists.
  return join(FW_DIR, `${name}.framework`, name);
}

function infoPlist(name) {
  for (const p of [join(FW_DIR, `${name}.framework/Resources/Info.plist`), join(FW_DIR, `${name}.framework/Versions/A/Resources/Info.plist`), join(FW_DIR, `${name}.framework/Info.plist`)]) {
    if (!existsSync(p)) continue;
    try {
      const json = JSON.parse(execFileSync("plutil", ["-convert", "json", "-o", "-", p], { encoding: "utf8" }));
      return { bundleId: json.CFBundleIdentifier ?? null, version: json.CFBundleShortVersionString ?? json.CFBundleVersion ?? null };
    } catch {}
  }
  return { bundleId: null, version: null };
}

async function exportsOf(bin) {
  try {
    const { stdout } = await run("dyld_info", ["-exports", bin], { maxBuffer: 256 << 20 });
    return stdout.split("\n").map((l) => l.trim().split(/\s+/)[1]).filter((s) => s && s.startsWith("_"));
  } catch {
    return null;
  }
}

async function linkedOf(bin) {
  try {
    const { stdout } = await run("dyld_info", ["-linked_dylibs", bin], { maxBuffer: 64 << 20 });
    return stdout.split("\n").map((l) => l.trim()).filter((l) => l.startsWith("/")).map((l) => l.split(/\s+/)[0]);
  } catch {
    return [];
  }
}

async function objcOf(bin) {
  try {
    const { stdout } = await run(DUMP, [bin], { maxBuffer: 512 << 20, timeout: 30000 });
    return { classes: JSON.parse(stdout).classes, loaded: true };
  } catch (e) {
    return { classes: [], loaded: false, error: String(e.stderr || e.signal || e.message).trim().slice(0, 300) };
  }
}

async function demangle(symbols) {
  if (!symbols.length) return [];
  const out = [];
  for (let i = 0; i < symbols.length; i += 2000) {
    const chunk = symbols.slice(i, i + 2000);
    // swift-demangle reads stdin; promisified execFile can't feed it, so use execFileSync.
    out.push(...execFileSync("xcrun", ["swift-demangle", "--simplified", "--compact"], { input: chunk.join("\n"), encoding: "utf8", maxBuffer: 256 << 20 }).split("\n").slice(0, chunk.length));
  }
  return out;
}

async function one(name) {
  const bin = binaryPath(name);
  const [exp, linked, objc] = await Promise.all([exportsOf(bin), linkedOf(bin), objcOf(bin)]);
  const exportsList = exp ?? [];
  const objcClassSyms = exportsList.filter((s) => s.startsWith("_OBJC_CLASS_$_")).map((s) => s.slice(14));
  const swiftSyms = exportsList.filter((s) => s.startsWith("_$s"));
  const cSyms = exportsList
    .filter((s) => !s.startsWith("_OBJC_") && !s.startsWith("_$s") && !s.startsWith("__") && !s.startsWith("_associated conformance"))
    .map((s) => s.slice(1))
    .sort();
  const swiftDemangled = (await demangle(swiftSyms.map((s) => s.slice(1)))).filter(Boolean);
  const record = {
    name,
    ...infoPlist(name),
    hasBinary: exp !== null,
    loaded: objc.loaded,
    loadError: objc.error ?? null,
    linked: linked.filter((l) => l.includes(".framework/")).map((l) => l.match(/([^/]+)\.framework\//)[1]).filter((l) => l !== name),
    exportCount: exportsList.length,
    functions: cSyms,
    objcExportedClasses: objcClassSyms.sort(),
    swift: swiftDemangled.sort(),
    classes: objc.classes,
  };
  writeFileSync(join(OUT, `${name}.json`), JSON.stringify(record));
  return record;
}

let done = 0;
const queue = [...names];
const workers = Array.from({ length: Math.max(2, os.cpus().length - 2) }, async () => {
  while (queue.length) {
    const name = queue.shift();
    try {
      const r = await one(name);
      if (++done % 100 === 0 || names.length < 20) console.log(`${done}/${names.length} ${name} classes=${r.classes.length} fns=${r.functions.length} swift=${r.swift.length}`);
    } catch (e) {
      console.error(`FAIL ${name}: ${e.message}`);
    }
  }
});
await Promise.all(workers);
console.log(`done ${done}/${names.length}`);
