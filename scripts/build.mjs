// Build the static site into dist/ from data/, guides/ and samples/.
//   npm run build
import { readFileSync, writeFileSync, mkdirSync, readdirSync, existsSync, rmSync, cpSync } from "node:fs";
import { join, dirname, extname } from "node:path";
import { fileURLToPath } from "node:url";
import { marked } from "marked";
import hljs from "highlight.js";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const DIST = join(ROOT, "dist");
const OS = JSON.parse(readFileSync(join(ROOT, "data/os.json"), "utf8")); // { name, version, build }
const REPO = "https://github.com/romellogoodman/macos-backstage";
const SITE = "https://backstage.romellogoodman.com";

rmSync(DIST, { recursive: true, force: true });
mkdirSync(join(DIST, "api"), { recursive: true });

// ---------- labels ----------
const AREAS = {
  "ai-ml": "AI and machine learning",
  "siri-intelligence": "Siri and Apple Intelligence",
  "media-audio": "Media and audio",
  "graphics-display": "Graphics and display",
  "windows-ui": "Windows and UI",
  "input-accessibility": "Input and accessibility",
  "system-services": "System services",
  "networking-wireless": "Networking and wireless",
  "devices-continuity": "Devices and Continuity",
  "security-privacy": "Security and privacy",
  "cloud-sync": "iCloud and sync",
  "apps-internal": "Apple app internals",
  communication: "Messages, calls and mail",
  "health-fitness": "Health and fitness",
  "location-maps": "Location and maps",
  "commerce-wallet": "Wallet and commerce",
  "files-storage": "Files and storage",
  "home-devices": "Home",
  "developer-diagnostics": "Developer and diagnostics",
  other: "Other",
};
const USABILITY = {
  callable: ["Callable", "Probably usable from your own code"],
  entitled: ["Needs entitlements", "The work happens in an Apple process that checks entitlements"],
  internal: ["Internal", "Plumbing for one Apple app or daemon"],
  unknown: ["Unclear", "Too little to go on"],
};

// ---------- helpers ----------
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
const fmt = (n) => n.toLocaleString("en-US");
const write = (path, html) => {
  mkdirSync(dirname(join(DIST, path)), { recursive: true });
  writeFileSync(join(DIST, path), html);
};
const inlineCode = (s) => esc(s).replace(/`([^`]+)`/g, "<code>$1</code>");

marked.use({
  renderer: {
    code({ text, lang }) {
      const language = hljs.getLanguage(lang || "") ? lang : null;
      const html = language ? hljs.highlight(text, { language }).value : esc(text);
      return `<pre class="code"><code>${html}</code></pre>`;
    },
  },
});

// ---------- Objective-C type encodings -> readable declarations ----------
function decodeType(s, i = 0) {
  while ("rnNoORV".includes(s[i]) && i < s.length) i++; // qualifiers
  const c = s[i];
  const simple = { c: "char", i: "int", s: "short", l: "long", q: "long long", C: "unsigned char", I: "unsigned int", S: "unsigned short", L: "unsigned long", Q: "unsigned long long", f: "float", d: "double", D: "long double", B: "BOOL", v: "void", "*": "char *", "#": "Class", ":": "SEL", "?": "void *" };
  if (c === "@") {
    if (s[i + 1] === "?") return ["id /* block */", i + 2];
    if (s[i + 1] === '"') {
      const end = s.indexOf('"', i + 2);
      const name = s.slice(i + 2, end);
      return [name.startsWith("<") ? `id${name}` : `${name} *`, end + 1];
    }
    return ["id", i + 1];
  }
  if (c === "^") {
    if (s[i + 1] === "?") return ["void * /* function */", i + 2];
    const [t, j] = decodeType(s, i + 1);
    return [t.endsWith("*") ? `${t}*` : `${t} *`, j];
  }
  if (c === "{" || c === "(") {
    const close = c === "{" ? "}" : ")";
    let depth = 0, j = i;
    for (; j < s.length; j++) {
      if (s[j] === c) depth++;
      else if (s[j] === close && --depth === 0) break;
    }
    const inner = s.slice(i + 1, j);
    const name = inner.split("=")[0];
    return [`${c === "{" ? "struct" : "union"} ${name === "?" || name === "" ? "{…}" : name}`, j + 1];
  }
  if (c === "[") {
    let j = i + 1;
    while (/\d/.test(s[j])) j++;
    const n = s.slice(i + 1, j);
    const [t, k] = decodeType(s, j);
    return [`${t}[${n}]`, k + 1];
  }
  if (c === "b") {
    let j = i + 1;
    while (/\d/.test(s[j])) j++;
    return [`unsigned int : ${s.slice(i + 1, j)}`, j];
  }
  if (c === "j") {
    const [t, j] = decodeType(s, i + 1);
    return [`_Complex ${t}`, j];
  }
  if (c === "A") {
    const [t, j] = decodeType(s, i + 1);
    return [`_Atomic ${t}`, j];
  }
  return [simple[c] ?? "id", i + 1];
}
function decodeTypes(enc) {
  const out = [];
  let i = 0;
  try {
    while (i < enc.length) {
      const [t, j] = decodeType(enc, i);
      out.push(t);
      i = j;
      while (/\d/.test(enc[i] ?? "")) i++;
    }
  } catch {}
  return out;
}
function methodDecl(sign, sel, enc) {
  const t = decodeTypes(enc);
  const ret = t[0] ?? "id";
  const args = t.slice(3);
  if (!sel.includes(":")) return `${sign} (${ret})${sel}`;
  const parts = sel.split(":").slice(0, -1);
  return `${sign} (${ret})` + parts.map((p, k) => `${p}:(${args[k] ?? "id"})arg${k + 1}`).join(" ");
}
function propertyDecl(name, attrs) {
  const a = attrs.split(",");
  let type = "id";
  const flags = [];
  for (const x of a) {
    if (x[0] === "T") type = decodeType(x.slice(1))[0];
    else if (x === "R") flags.push("readonly");
    else if (x === "C") flags.push("copy");
    else if (x === "&") flags.push("strong");
    else if (x === "W") flags.push("weak");
    else if (x === "N") flags.push("nonatomic");
    else if (x[0] === "G") flags.push(`getter=${x.slice(1)}`);
    else if (x[0] === "S") flags.push(`setter=${x.slice(1)}`);
  }
  const sep = type.endsWith("*") ? "" : " ";
  return `@property ${flags.length ? `(${flags.join(", ")}) ` : ""}${type}${sep}${name};`;
}

// ---------- load data ----------
const index = JSON.parse(readFileSync(join(ROOT, "data/index.json"), "utf8"));
const summaries = new Map();
// batch-*.jsonl first, then <version>.jsonl in ascending version order, so the newest entry wins
const versionParts = (f) => f.replace(/\.jsonl$/, "").split(".").map((n) => parseInt(n, 10) || 0);
const compareVersions = (a, b) => {
  const x = versionParts(a), y = versionParts(b);
  for (let i = 0; i < Math.max(x.length, y.length); i++) if ((x[i] ?? 0) !== (y[i] ?? 0)) return (x[i] ?? 0) - (y[i] ?? 0);
  return 0;
};
const summaryFiles = readdirSync(join(ROOT, "data/summaries")).filter((f) => f.endsWith(".jsonl"));
const orderedSummaries = [...summaryFiles.filter((f) => f.startsWith("batch-")).sort(), ...summaryFiles.filter((f) => !f.startsWith("batch-")).sort(compareVersions)];
for (const f of orderedSummaries) {
  for (const line of readFileSync(join(ROOT, "data/summaries", f), "utf8").split("\n")) {
    if (line.trim()) {
      const o = JSON.parse(line);
      summaries.set(o.name, o);
    }
  }
}
const guides = new Map();
for (const f of readdirSync(join(ROOT, "guides")).filter((f) => f.endsWith(".md"))) {
  const src = readFileSync(join(ROOT, "guides", f), "utf8");
  const m = src.match(/^---\n([\s\S]*?)\n---\n([\s\S]*)$/);
  const meta = Object.fromEntries(m[1].split("\n").map((l) => [l.slice(0, l.indexOf(":")).trim(), l.slice(l.indexOf(":") + 1).trim()]));
  guides.set(meta.framework, { ...meta, body: m[2] });
}
const changesDir = join(ROOT, "data/changes");
const changes = (existsSync(changesDir) ? readdirSync(changesDir).filter((f) => f.endsWith(".json")) : [])
  .map((f) => JSON.parse(readFileSync(join(changesDir, f), "utf8")))
  .sort((a, b) => compareVersions(b.to.version + ".jsonl", a.to.version + ".jsonl")); // newest first
const latest = changes[0];
const newFrameworks = new Set(latest?.frameworks?.added ?? []);
const names = new Set(index.map((d) => d.name));
const usedBy = new Map();
const frameworks = new Map();
for (const { name } of index) {
  const d = JSON.parse(readFileSync(join(ROOT, "data/frameworks", `${name}.json`), "utf8"));
  frameworks.set(name, d);
  for (const l of d.linked) if (names.has(l)) usedBy.set(l, [...(usedBy.get(l) ?? []), name]);
}
const totals = { classes: 0, methods: 0, functions: 0, swiftTypes: 0 };
for (const d of index) for (const k in totals) totals[k] += d.counts[k];

// ---------- layout ----------
const page = ({ title, description, body, path }) => `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)}</title>
<meta name="description" content="${esc(description)}">
<link rel="stylesheet" href="/assets/style.css">
<script src="/assets/app.js" defer></script>
</head>
<body>
<header class="topbar">
  <div class="topbar-inner">
    <a class="wordmark" href="/">Backstage</a>
    <nav>
      <a href="/#guides"${path === "/" ? "" : ""}>Guides</a>
      <a href="/frameworks/"${path === "/frameworks/" ? ' aria-current="page"' : ""}>All frameworks</a>
      ${changes.length ? `<a href="/changes/"${path.startsWith("/changes/") ? ' aria-current="page"' : ""}>What changed</a>` : ""}
      <a href="/about/"${path === "/about/" ? ' aria-current="page"' : ""}>About</a>
    </nav>
    <div class="search" data-search>
      <input type="search" name="q" placeholder="Search frameworks" aria-label="Search frameworks" autocomplete="off" spellcheck="false">
      <ol class="search-results" hidden></ol>
    </div>
  </div>
</header>
<main>
${body}
</main>
<footer class="footer">
  <p>Backstage is an unofficial reference. It isn't made, endorsed or reviewed by Apple. Private APIs can change in any update, and apps that use them are rejected from the App Store.</p>
  <p>Symbols from macOS ${esc(OS.version)} (${esc(OS.build)}). <a href="${REPO}">Source on GitHub</a></p>
</footer>
</body>
</html>
`;

const usabilityTag = (u) => (u ? `<span class="tag tag-${u}" title="${esc(USABILITY[u][1])}">${esc(USABILITY[u][0])}</span>` : "");

// ---------- what changed ----------
const CAP = 100;
const fwLink = (n) => (names.has(n) ? `<a href="/frameworks/${esc(n)}/">${esc(n)}</a>` : esc(n));
const codeList = (items) => `<ul class="fnlist">${items.slice(0, CAP).map((x) => `<li><code>${esc(x)}</code></li>`).join("")}</ul>${items.length > CAP ? `<p class="muted">and ${fmt(items.length - CAP)} more</p>` : ""}`;
const methodGroups = (m) => Object.entries(m ?? {}).map(([cls, sels]) => ({ cls, sels }));
const methodCount = (m) => Object.values(m ?? {}).reduce((n, a) => n + a.length, 0);
const changeSize = (c) => (c.classesAdded?.length ?? 0) + (c.classesRemoved?.length ?? 0) + methodCount(c.methodsAdded) + methodCount(c.methodsRemoved) + (c.functionsAdded?.length ?? 0) + (c.functionsRemoved?.length ?? 0) + (c.swiftTypesAdded?.length ?? 0) + (c.swiftTypesRemoved?.length ?? 0);
const plural = (n = 0, one, many) => `${fmt(n)} ${n === 1 ? one : many}`;
const changeSummary = (c) => {
  const parts = [];
  const add = (n, label) => n && parts.push(label);
  add(c.classesAdded?.length, `${plural(c.classesAdded?.length, "class", "classes")} added`);
  add(c.classesRemoved?.length, `${plural(c.classesRemoved?.length, "class", "classes")} removed`);
  add(methodCount(c.methodsAdded), `${plural(methodCount(c.methodsAdded), "method", "methods")} added`);
  add(methodCount(c.methodsRemoved), `${plural(methodCount(c.methodsRemoved), "method", "methods")} removed`);
  add(c.functionsAdded?.length, `${plural(c.functionsAdded?.length, "C symbol", "C symbols")} added`);
  add(c.functionsRemoved?.length, `${plural(c.functionsRemoved?.length, "C symbol", "C symbols")} removed`);
  add(c.swiftTypesAdded?.length, `${plural(c.swiftTypesAdded?.length, "Swift type", "Swift types")} added`);
  add(c.swiftTypesRemoved?.length, `${plural(c.swiftTypesRemoved?.length, "Swift type", "Swift types")} removed`);
  return parts.join(", ");
};
const changeDetails = (c) => {
  const block = (title, items) => (items?.length ? `<h4>${title} <span class="count">${fmt(items.length)}</span></h4>${codeList(items)}` : "");
  const methods = (title, m) => {
    const groups = methodGroups(m);
    if (!groups.length) return "";
    let left = CAP, shown = "";
    for (const { cls, sels } of groups) {
      if (left <= 0) break;
      shown += `<p class="muted"><code>${esc(cls)}</code></p><ul class="fnlist">${sels.slice(0, left).map((x) => `<li><code>${esc(x)}</code></li>`).join("")}</ul>`;
      left -= sels.length;
    }
    const total = methodCount(m);
    return `<h4>${title} <span class="count">${fmt(total)}</span></h4>${shown}${total > CAP ? `<p class="muted">and more, ${fmt(total)} in all</p>` : ""}`;
  };
  return block("Classes added", c.classesAdded) + block("Classes removed", c.classesRemoved) + block("C symbols added", c.functionsAdded) + block("C symbols removed", c.functionsRemoved) + block("Swift types added", c.swiftTypesAdded) + block("Swift types removed", c.swiftTypesRemoved) + methods("Methods added", c.methodsAdded) + methods("Methods removed", c.methodsRemoved);
};
const frameworkChangesHtml = (name) => {
  if (!latest) return "";
  const c = latest.changed?.[name];
  const stopped = (latest.frameworks?.stoppedLoading ?? []).includes(name);
  const started = (latest.frameworks?.startedLoading ?? []).includes(name);
  if (!c && !stopped && !started) return "";
  return `<section class="changes">
      <h2>Changes in macOS ${esc(latest.to.version)}</h2>
      ${stopped ? `<p>This framework no longer loads with dlopen as of macOS ${esc(latest.to.version)}.</p>` : ""}${started ? `<p>This framework now loads with dlopen as of macOS ${esc(latest.to.version)}.</p>` : ""}
      ${c ? `<p>${esc(changeSummary(c))}, compared with macOS ${esc(latest.from.version)}.</p>${changeDetails(c)}` : ""}
    </section>`;
};

// ---------- for coding agents ----------
// Every framework page has a Markdown twin at /frameworks/<Name>.md, and /llms.txt is the index.
// Method signatures stay in /api/<Name>.json: as Markdown they would double the size of the site.
const LANG = { ".swift": "swift", ".m": "objc", ".c": "c" };
const frameworkPrompt = (name, g) =>
  `I want to use the private macOS framework ${name} from my own code. Read ${SITE}/frameworks/${name}.md first: it lists every class, Swift type and C symbol ${name} exports on macOS ${OS.version}` +
  (g ? `, and has a guide with sample code that was compiled and run there.` : `. Its one-line description was inferred by a language model from symbol names, so trust the symbols over it.`) +
  ` Method signatures for each class are in ${SITE}/api/${name}.json.\n\nPrivate frameworks have no headers and can change in any macOS update. Load it with dlopen, declare only what you call, and treat any signature not used in a tested sample as a guess to check before relying on it.`;
const agentPrompt = `When a task needs a private macOS framework (anything in /System/Library/PrivateFrameworks), look it up on Backstage first. ${SITE}/llms.txt explains the site. Each framework has a Markdown page at ${SITE}/frameworks/<Name>.md with every class, Swift type and C symbol it exports, and the ones with a guide include sample code that was compiled and run. Method signatures are in ${SITE}/api/<Name>.json. Prefer calls used in a tested sample, and treat everything else as unverified until you've tried it.`;
const guideMarkdown = (g, heading = "##") => {
  const sample = join(ROOT, "samples", g.sample);
  return `${heading} Guide: ${g.title}

${g.status === "works" ? `Sample tested on macOS ${g.tested}.` : `Limited: parts of this framework didn't work when tested on macOS ${g.tested}; the guide says which.`} Side effects: ${g.sideEffects}

${g.body.trim().replace(/^(#{2,})/gm, (h) => (heading === "##" ? h + "#" : h + "##").slice(0, 6))}

${heading}# Sample code (${g.sample.split("/").pop()})

\`\`\`${LANG[extname(sample)]}
${readFileSync(sample, "utf8").trimEnd()}
\`\`\`
`;
};
const frameworkMarkdown = (name, d, s, g, functions, swiftTypes) => {
  const lines = [`# ${name}`, "", `> ${g ? g.blurb : s?.summary ?? `${name}, a private macOS framework.`}`, ""];
  lines.push(`Private framework at \`/System/Library/PrivateFrameworks/${name}.framework\`, read from macOS ${OS.version} (${OS.build}).${d.bundleId ? ` Bundle ID \`${d.bundleId}\`.` : ""} Loads with dlopen: ${d.loaded ? "yes" : `no (${d.loadError})`}.`);
  if (!g && s) lines.push("", `The description above was inferred by a language model from symbol names and not checked by hand (confidence: ${s.confidence}).`);
  lines.push("", `Web page: ${SITE}/frameworks/${name}/`, "");
  if (g) lines.push(guideMarkdown(g));
  lines.push("## Symbols", "", `${fmt(d.classes.length)} Objective-C classes, ${fmt(swiftTypes.length)} Swift types, ${fmt(functions.length)} C functions and globals. Method and property declarations for each class are in ${SITE}/api/${name}.json (\`classes[].n\` name, \`s\` superclass, \`pr\` properties, \`cm\` class methods, \`im\` instance methods).`);
  if (d.classes.length) lines.push("", "### Objective-C classes", "", ...d.classes.map((c) => `- \`${c.name}\`${c.super ? ` : ${c.super}` : ""}`));
  if (swiftTypes.length) lines.push("", "### Swift types", "", ...swiftTypes.map((t) => `- ${t.kind === "type" ? "" : t.kind + " "}\`${t.name}\``));
  if (functions.length) lines.push("", "### C functions and globals", "", ...functions.map((f) => `- \`${f}\``));
  return lines.join("\n") + "\n";
};
const promptBlock = (id, text, label = "Prompt") => `
<div class="sample prompt">
  <div class="sample-bar"><span>${esc(label)}</span><button type="button" data-copy>Copy prompt</button></div>
  <pre class="code" id="${id}"><code>${esc(text)}</code></pre>
</div>`;

// ---------- framework pages ----------
const searchIndex = [];
for (const meta of index) {
  const d = frameworks.get(meta.name);
  const s = summaries.get(meta.name);
  const g = guides.get(meta.name);
  searchIndex.push({ n: meta.name, s: g ? g.blurb : s?.summary ?? "", a: s?.area ?? "other", u: s?.usability ?? "unknown", g: g ? g.title : undefined, c: meta.counts.classes + meta.counts.functions + meta.counts.swiftTypes });

  // API json for the symbol browser (methods are only loaded when a class is opened)
  const api = {
    classes: d.classes.map((c) => ({
      n: c.name,
      s: c.super,
      p: c.protocols,
      pr: c.properties.map(([n, a]) => propertyDecl(n, a)),
      cm: c.classMethods.map(([sel, t]) => methodDecl("+", sel, t)),
      im: c.instanceMethods.map(([sel, t]) => methodDecl("-", sel, t)),
    })),
    swift: d.swift.map((t) => ({ n: t.name, k: t.kind, m: t.members })),
  };
  writeFileSync(join(DIST, "api", `${meta.name}.json`), JSON.stringify(api));

  const functions = [...new Set(d.functions)];
  const swiftTypes = d.swift.filter((t) => t.name !== "(global)");
  const linked = d.linked.filter((l) => names.has(l));
  const users = usedBy.get(meta.name) ?? [];

  let lead = "";
  let guideHtml = "";
  if (g) {
    const stale = g.tested && g.tested !== OS.version;
    const testedLine = g.status === "works" ? `Sample tested on macOS ${esc(g.tested)}` : `Limited on macOS ${esc(g.tested)}`;
    const sampleFile = join(ROOT, "samples", g.sample);
    const lang = { ".swift": "swift", ".m": "objectivec", ".c": "c" }[extname(sampleFile)];
    const code = readFileSync(sampleFile, "utf8");
    lead = `<p class="abstract">${inlineCode(g.blurb)}</p>`;
    guideHtml = `
<section class="guide">
  <h2>${esc(g.title)}</h2>
  <p class="tested ${g.status === "works" ? "ok" : "limited"}">${testedLine} · ${esc(g.sideEffects)}</p>
  ${stale ? `<p class="note">Sample last tested on macOS ${esc(g.tested)}; the symbols below are from macOS ${esc(OS.version)}.</p>` : ""}
  <div class="prose">${marked.parse(g.body)}</div>
  <h3 id="sample">Sample code</h3>
  <div class="sample">
    <div class="sample-bar"><span>${esc(g.sample.split("/").pop())}</span><button type="button" data-copy>Copy</button></div>
    <pre class="code"><code>${hljs.highlight(code, { language: lang }).value}</code></pre>
  </div>
  <p class="note">Calls used in the sample were run on macOS ${esc(g.tested)} on Apple silicon. Other calls named on this page are described from their names and haven't been tested.</p>
</section>`;
  } else if (s) {
    lead = `<p class="abstract">${inlineCode(s.summary)}</p>
<p class="inferred">Inferred from symbol names by a language model and not checked by hand. Confidence: ${esc(s.confidence)}.</p>`;
  }

  const classList = d.classes.map((c) => `<details class="sym" data-class="${esc(c.name)}"><summary><code>${esc(c.name)}</code></summary></details>`).join("");
  const swiftList = swiftTypes.map((t) => `<details class="sym" data-swift="${esc(t.name)}"><summary><code>${esc(t.kind === "type" ? "" : t.kind + " ")}${esc(t.name)}</code></summary></details>`).join("");
  const fnList = functions.map((f) => `<li><code>${esc(f)}</code></li>`).join("");

  const body = `
<div class="doc">
  <article class="doc-main">
    <nav class="crumbs"><a href="/frameworks/">Frameworks</a> › ${esc(meta.name)}</nav>
    <p class="kind">Private framework${newFrameworks.has(meta.name) ? ` <span class="tag tag-new">New in macOS ${esc(latest.to.version)}</span>` : ""}</p>
    <h1>${esc(meta.name)}</h1>
    ${lead}
    ${guideHtml}
    ${frameworkChangesHtml(meta.name)}
    <section class="topics" data-framework="${esc(meta.name)}">
      <h2>Symbols</h2>
      ${meta.counts.classes + functions.length + swiftTypes.length > 0 ? `<input class="filter" type="search" placeholder="Filter symbols" aria-label="Filter symbols">` : `<p>This framework exports no classes, functions or Swift types${d.hasBinary ? "" : " (no binary was found for it)"}.</p>`}
      ${d.classes.length ? `<h3>Objective-C classes <span class="count">${fmt(d.classes.length)}</span></h3><div class="symlist">${classList}</div>` : ""}
      ${swiftTypes.length ? `<h3>Swift types <span class="count">${fmt(swiftTypes.length)}</span></h3><div class="symlist">${swiftList}</div>` : ""}
      ${functions.length ? `<h3>C functions and globals <span class="count">${fmt(functions.length)}</span></h3><ul class="fnlist">${fnList}</ul>` : ""}
    </section>
  </article>
  <aside class="doc-side">
    <dl>
      <dt>Use with a coding agent</dt>
      <dd class="agent-links"><a href="/frameworks/${esc(meta.name)}.md">Open as Markdown</a><br><button type="button" class="textbutton" data-copy-url="/frameworks/${esc(meta.name)}.md">Copy Markdown</button><br><button type="button" class="textbutton" data-copy-text="${esc(frameworkPrompt(meta.name, g))}">Copy prompt</button></dd>
      ${s ? `<dt>Area</dt><dd><a href="/frameworks/?area=${esc(s.area)}">${esc(AREAS[s.area] ?? s.area)}</a></dd>` : ""}
      ${s ? `<dt>Usable?</dt><dd>${usabilityTag(s.usability)}<br><span class="muted">${esc(USABILITY[s.usability]?.[1] ?? "")}${g ? "" : " (inferred)"}</span></dd>` : ""}
      ${d.bundleId ? `<dt>Bundle ID</dt><dd><code>${esc(d.bundleId)}</code></dd>` : ""}
      <dt>Path</dt><dd><code>/System/Library/PrivateFrameworks/${esc(meta.name)}.framework</code></dd>
      <dt>Loads with dlopen</dt><dd>${d.loaded ? "Yes" : `No: <span class="muted">${esc(d.loadError)}</span>`}</dd>
      <dt>Size</dt><dd>${fmt(meta.counts.classes)} classes, ${fmt(meta.counts.methods)} methods<br>${fmt(functions.length)} C symbols, ${fmt(swiftTypes.length)} Swift types</dd>
      ${linked.length ? `<dt>Uses</dt><dd class="links">${linked.map((l) => `<a href="/frameworks/${esc(l)}/">${esc(l)}</a>`).join(" ")}</dd>` : ""}
      ${users.length ? `<dt>Used by ${fmt(users.length)}</dt><dd class="links">${users.slice(0, 40).map((l) => `<a href="/frameworks/${esc(l)}/">${esc(l)}</a>`).join(" ")}${users.length > 40 ? ` <span class="muted">and ${fmt(users.length - 40)} more</span>` : ""}</dd>` : ""}
    </dl>
  </aside>
</div>`;
  write(`frameworks/${meta.name}.md`, frameworkMarkdown(meta.name, d, s, g, functions, swiftTypes));
  write(`frameworks/${meta.name}/index.html`, page({ title: `${meta.name} · Backstage`, description: g ? g.blurb : s?.summary ?? `${meta.name}, a private macOS framework`, body, path: "/frameworks/x" }));
}
writeFileSync(join(DIST, "search.json"), JSON.stringify(searchIndex));

// llms.txt: the index an agent starts from, plus every framework in one line and every guide in full.
const guidesByTitle = [...guides.values()].sort((a, b) => a.title.localeCompare(b.title));
write("llms.txt", `# Backstage

> Unofficial reference for the ${fmt(index.length)} private frameworks in macOS ${OS.version} (${OS.build}), the ones in /System/Library/PrivateFrameworks: every class, method, C function and Swift type they export, with ${guidesByTitle.length} hand-written guides whose sample code was compiled and run. Not made or endorsed by Apple.

How much to trust what you read here:

- Symbol lists and method signatures were read from the frameworks themselves, so the names are real. Signatures come from Objective-C type encodings, which don't name arguments or say what an id is.
- Guides were tested: the calls their samples make were run on the macOS version each guide lists. Other calls a guide names are described from their names.
- One-line descriptions on framework pages without a guide were inferred by a language model from symbol names and not checked.
- Private frameworks have no headers, can change in any macOS update, and many need entitlements a normal app can't have.

## Files

- [All frameworks](${SITE}/frameworks/llms.txt): one line per framework, with its description and whether it has a guide
- [All guides](${SITE}/guides/llms.txt): every guide in full, with its sample code, in one file
- Each framework: ${SITE}/frameworks/<Name>.md has its symbols (and its guide, if it has one); ${SITE}/api/<Name>.json has method and property declarations for each class

## Guides

${guidesByTitle.map((g) => `- [${g.title}](${SITE}/frameworks/${g.framework}.md) (${g.framework}${g.status === "works" ? "" : ", limited"}): ${g.blurb}`).join("\n")}
`);
write("frameworks/llms.txt", `# Backstage: all ${fmt(index.length)} private frameworks in macOS ${OS.version}

> One line each: the framework's Markdown page and what it's for. Descriptions marked (inferred) were written by a language model from symbol names and not checked. Start at ${SITE}/llms.txt for how to use this site.

${index.map(({ name }) => {
  const g = guides.get(name);
  const s = summaries.get(name);
  return `- [${name}](${SITE}/frameworks/${name}.md)${g ? ` (guide: ${g.title})` : ""}: ${g ? g.blurb : s ? `${s.summary} (inferred)` : "no description"}`;
}).join("\n")}
`);
write("guides/llms.txt", `# Backstage: all ${guidesByTitle.length} guides

> Every guide in full, with its sample code. Each was tested on the macOS version it lists. Start at ${SITE}/llms.txt for how to use this site.

${guidesByTitle.map((g) => `# ${g.framework}\n\n> ${g.blurb}\n\nWeb page: ${SITE}/frameworks/${g.framework}/\n\n${guideMarkdown(g)}`).join("\n---\n\n")}`);

// ---------- home ----------
const guideList = [...guides.values()].sort((a, b) => a.title.localeCompare(b.title));
const areaCounts = {};
for (const s of summaries.values()) areaCounts[s.area] = (areaCounts[s.area] ?? 0) + 1;
const usableCount = [...summaries.values()].filter((s) => s.usability === "callable").length;

write(
  "index.html",
  page({
    title: "Backstage: the private frameworks inside macOS",
    description: `Reference pages for the ${fmt(index.length)} private frameworks in macOS ${OS.version}, and tested guides to the ones worth trying.`,
    path: "/",
    body: `
<section class="hero">
  <h1>Backstage</h1>
  <p class="hero-sub">The ${fmt(index.length)} private frameworks inside macOS ${esc(OS.version)}: every class, method and function they expose, with tested guides to the ones worth trying.</p>
  <p class="stats">${fmt(totals.classes)} classes · ${fmt(totals.methods)} methods · ${fmt(totals.functions)} C symbols · ${fmt(totals.swiftTypes)} Swift types</p>
  ${latest ? `<p class="stats"><a href="/changes/${esc(latest.to.version)}/">What changed in macOS ${esc(latest.to.version)}</a></p>` : ""}
</section>

<section class="home-section" id="guides">
  <h2>Guides</h2>
  <p class="section-sub">Each one has sample code that was compiled and run on the macOS version listed on its page.</p>
  <ul class="guide-list">
    ${guideList
      .map(
        (g) => `<li>
      <a href="/frameworks/${esc(g.framework)}/">${esc(g.title)}</a>
      <code>${esc(g.framework)}</code>${g.status === "works" ? "" : ' <span class="tag tag-entitled">Limited</span>'}
      <p>${inlineCode(g.blurb)}</p>
    </li>`,
      )
      .join("")}
  </ul>
</section>

<section class="home-section" id="agents">
  <h2>Use with a coding agent</h2>
  <p class="section-sub">Give your agent <a href="/llms.txt">${SITE.replace("https://", "")}/llms.txt</a>, or paste this into its instructions (AGENTS.md or CLAUDE.md). Every framework page also has a Markdown version and its own prompt.</p>
  ${promptBlock("agent-prompt", agentPrompt)}
</section>

<section class="home-section">
  <h2>Browse by area</h2>
  <p class="section-sub">${fmt(usableCount)} frameworks look usable from your own code. <a href="/frameworks/?usable=callable">Show only those</a></p>
  <ul class="area-list">
    ${Object.entries(AREAS)
      .filter(([k]) => areaCounts[k])
      .sort((a, b) => areaCounts[b[0]] - areaCounts[a[0]])
      .map(([k, label]) => `<li><a href="/frameworks/?area=${k}">${esc(label)}</a> <span class="count">${fmt(areaCounts[k])}</span></li>`)
      .join("")}
  </ul>
</section>
`,
  }),
);

// ---------- browse ----------
const allList = index
  .map((d) => {
    const s = summaries.get(d.name);
    const g = guides.get(d.name);
    return `<li data-name="${esc(d.name)}"><a href="/frameworks/${esc(d.name)}/">${esc(d.name)}</a>${g ? ' <span class="tag tag-guide">Guide</span>' : ""}${newFrameworks.has(d.name) ? ' <span class="tag tag-new">New</span>' : ""} ${usabilityTag(s?.usability)}<p>${inlineCode(g ? g.blurb : s?.summary ?? "")}</p></li>`;
  })
  .join("");
write(
  "frameworks/index.html",
  page({
    title: "All frameworks · Backstage",
    description: `All ${fmt(index.length)} private frameworks in macOS ${OS.version}.`,
    path: "/frameworks/",
    body: `
<div class="browse">
  <h1>All frameworks</h1>
  <p class="inferred">Descriptions without a guide were inferred from symbol names by a language model and haven't been checked by hand.</p>
  <form class="filters" data-filters>
    <input type="search" name="q" placeholder="Filter by name or description" aria-label="Filter by name or description">
    <select name="area" aria-label="Area"><option value="">All areas</option>${Object.entries(AREAS)
      .filter(([k]) => areaCounts[k])
      .map(([k, l]) => `<option value="${k}">${esc(l)}</option>`)
      .join("")}</select>
    <select name="usable" aria-label="Usability"><option value="">Any usability</option>${Object.entries(USABILITY)
      .map(([k, [l]]) => `<option value="${k}">${esc(l)}</option>`)
      .join("")}</select>
    <label><input type="checkbox" name="guides"> With a guide</label>
  </form>
  <p class="result-count" aria-live="polite">${fmt(index.length)} frameworks</p>
  <ul class="fw-list">${allList}</ul>
</div>`,
  }),
);

// ---------- changes ----------
if (changes.length) {
  const totalsLine = (t) => {
    const parts = [
      [t.frameworksAdded, "framework", "frameworks", "added"], [t.frameworksRemoved, "framework", "frameworks", "removed"],
      [t.classesAdded, "class", "classes", "added"], [t.classesRemoved, "class", "classes", "removed"],
      [t.methodsAdded, "method", "methods", "added"], [t.methodsRemoved, "method", "methods", "removed"],
      [t.functionsAdded, "C symbol", "C symbols", "added"], [t.functionsRemoved, "C symbol", "C symbols", "removed"],
      [t.swiftTypesAdded, "Swift type", "Swift types", "added"], [t.swiftTypesRemoved, "Swift type", "Swift types", "removed"],
    ].filter(([n]) => n);
    return parts.length ? parts.map(([n, one, many, verb]) => `${plural(n, one, many)} ${verb}`).join(" · ") : "No differences found";
  };
  write("changes/index.html", page({
    title: "What changed · Backstage",
    description: "What changed in the private frameworks between macOS versions.",
    path: "/changes/",
    body: `
<div class="browse">
  <h1>What changed</h1>
  <p class="inferred">Differences between the symbols found in two macOS versions. Each page compares one version with the one before it.</p>
  <ul class="fw-list">${changes.map((c) => `<li><a href="/changes/${esc(c.to.version)}/">macOS ${esc(c.from.version)} → ${esc(c.to.version)}</a><p>${esc(totalsLine(c.totals ?? {}))}</p></li>`).join("")}</ul>
</div>`,
  }));
  for (const c of changes) {
    const fw = c.frameworks ?? {};
    const linkList = (title, list, link = true) => (list?.length ? `<h3>${title} <span class="count">${fmt(list.length)}</span></h3><ul class="fnlist">${list.slice(0, CAP).map((n) => `<li>${link ? fwLink(n) : esc(n)}</li>`).join("")}</ul>${list.length > CAP ? `<p class="muted">and ${fmt(list.length - CAP)} more</p>` : ""}` : "");
    const changedList = Object.entries(c.changed ?? {}).map(([n, v]) => [n, v, changeSize(v)]).sort((a, b) => b[2] - a[2] || a[0].localeCompare(b[0]));
    write(`changes/${c.to.version}/index.html`, page({
      title: `What changed in macOS ${c.to.version} · Backstage`,
      description: `Private frameworks added, removed and changed between macOS ${c.from.version} and ${c.to.version}.`,
      path: "/changes/x",
      body: `
<div class="browse">
  <nav class="crumbs"><a href="/changes/">What changed</a> › macOS ${esc(c.to.version)}</nav>
  <h1>What changed in macOS ${esc(c.to.version)}</h1>
  <p>Compared with macOS ${esc(c.from.version)} (${esc(c.from.build)}). This is macOS ${esc(c.to.version)} (${esc(c.to.build)}).</p>
  <p class="stats">${esc(totalsLine(c.totals ?? {}))}</p>
  ${linkList("Frameworks added", fw.added)}
  ${linkList("Frameworks removed", fw.removed, false)}
  ${linkList("Frameworks that no longer load with dlopen", fw.stoppedLoading)}
  ${linkList("Frameworks that now load with dlopen", fw.startedLoading)}
  ${changedList.length ? `<h2>Changed frameworks <span class="count">${fmt(changedList.length)}</span></h2><p class="muted">Largest changes first.</p><div class="symlist">${changedList.slice(0, CAP).map(([n, v, size]) => `<details class="sym"><summary>${fwLink(n)} <span class="muted">${esc(changeSummary(v))}</span></summary><div class="members">${changeDetails(v)}</div></details>`).join("")}</div>${changedList.length > CAP ? `<p class="muted">and ${fmt(changedList.length - CAP)} more</p>` : ""}` : ""}
</div>`,
    }));
  }
}

// ---------- about ----------
write(
  "about/index.html",
  page({
    title: "About · Backstage",
    description: "How Backstage was made and how far to trust each part of it.",
    path: "/about/",
    body: `
<article class="doc-main prose about">
  <h1>About Backstage</h1>
  <p>macOS ships with about two and a half thousand frameworks in <code>/System/Library/PrivateFrameworks</code>. Apple publishes no headers or documentation for any of them. Backstage makes them browsable, and says plainly how sure it is about each part.</p>
  <h2>Three kinds of information</h2>
  <h3>Symbols: taken from the binaries</h3>
  <p>Every class, method, property, C function and Swift type on these pages was read from macOS ${esc(OS.version)} (${esc(OS.build)}). Each framework was loaded into a helper process that listed its Objective-C classes through the runtime; exported symbols came from <code>dyld_info</code>; Swift names were demangled with <code>swift-demangle</code>. Every name here really exists. The method signatures are rebuilt from Objective-C type encodings, so object types sometimes show only as <code>id</code>.</p>
  <h3>Descriptions: inferred</h3>
  <p>The one- or two-sentence description on most pages was written by a language model that saw only the symbol names. These descriptions are labelled as inferred. Treat them as a hint about where to look, not as documentation.</p>
  <h3>Guides: tested</h3>
  <p>${guides.size} frameworks have a guide with sample code that was compiled and run on Apple silicon, on the macOS version each guide lists. Each guide notes which calls were tested and which are only described from their names. Example output has machine-specific values replaced with placeholders.</p>
  <h2>Before you use a private API</h2>
  <ul>
    <li>Apps that call private APIs are rejected from the Mac App Store.</li>
    <li>Any macOS update can rename, remove or lock down these calls, as happened to Now Playing in macOS 15.4.</li>
    <li>Calling a function with the wrong signature crashes your process. The guides give signatures that worked; everything else is a guess.</li>
  </ul>
  <h2>Rebuild it yourself</h2>
  <p>The extractor, the site builder and every sample are in the <a href="${REPO}">GitHub repository</a>. Running <code>npm run extract</code> on another macOS version produces a new set of reference pages.</p>
</article>`,
  }),
);

write(
  "404.html",
  page({ title: "Not found · Backstage", description: "Page not found", path: "/404", body: `<div class="browse"><h1>Not found</h1><p>No page here. <a href="/frameworks/">Browse all frameworks</a>.</p></div>` }),
);

cpSync(join(ROOT, "site"), DIST, { recursive: true });
console.log(`built ${index.length} framework pages, ${guides.size} guides → dist/`);
