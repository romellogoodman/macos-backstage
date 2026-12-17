// Backstage: header search, the browse filters, the symbol browser and copy buttons.
let searchData;
const loadSearch = () => (searchData ??= fetch("/search.json").then((r) => r.json()));
const escapeHtml = (s) => String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);

function rank(items, q) {
  q = q.trim().toLowerCase();
  if (!q) return [];
  const scored = [];
  for (const it of items) {
    const n = it.n.toLowerCase();
    let score = n === q ? 100 : n.startsWith(q) ? 60 : n.includes(q) ? 40 : 0;
    if (!score && (it.s.toLowerCase().includes(q) || (it.g ?? "").toLowerCase().includes(q))) score = 10;
    if (!score) continue;
    if (it.g) score += 15;
    if (it.u === "callable") score += 5;
    scored.push([score, it]);
  }
  return scored.sort((a, b) => b[0] - a[0] || a[1].n.localeCompare(b[1].n)).map((x) => x[1]);
}

// ---- header search ----
for (const box of document.querySelectorAll("[data-search]")) {
  const input = box.querySelector("input");
  const list = box.querySelector("ol");
  let selected = -1;
  const render = async () => {
    const results = rank(await loadSearch(), input.value).slice(0, 12);
    selected = -1;
    list.hidden = !results.length;
    list.innerHTML = results
      .map((r) => `<li><a href="/frameworks/${encodeURIComponent(r.n)}/"><strong>${escapeHtml(r.n)}</strong><span>${escapeHtml(r.g ?? r.s.replace(/`/g, ""))}</span></a></li>`)
      .join("");
  };
  input.addEventListener("focus", loadSearch);
  input.addEventListener("input", render);
  input.addEventListener("keydown", (e) => {
    const links = [...list.querySelectorAll("a")];
    if (e.key === "ArrowDown" || e.key === "ArrowUp") {
      e.preventDefault();
      selected = Math.max(0, Math.min(links.length - 1, selected + (e.key === "ArrowDown" ? 1 : -1)));
      links.forEach((a, i) => a.setAttribute("aria-selected", i === selected));
    } else if (e.key === "Enter") {
      const target = links[Math.max(0, selected)];
      if (target) location.href = target.href;
    } else if (e.key === "Escape") {
      list.hidden = true;
      input.blur();
    }
  });
  document.addEventListener("click", (e) => {
    if (!box.contains(e.target)) list.hidden = true;
  });
  document.addEventListener("keydown", (e) => {
    if (e.key === "/" && document.activeElement === document.body) {
      e.preventDefault();
      input.focus();
    }
  });
}

// ---- browse page ----
const filters = document.querySelector("[data-filters]");
if (filters) {
  const rows = [...document.querySelectorAll(".fw-list li")];
  const count = document.querySelector(".result-count");
  const params = new URLSearchParams(location.search);
  for (const [k, v] of params) {
    const el = filters.elements[k];
    if (!el) continue;
    if (el.type === "checkbox") el.checked = v === "1";
    else el.value = v;
  }
  const apply = async () => {
    const data = await loadSearch();
    const byName = new Map(data.map((d) => [d.n, d]));
    const q = filters.q.value.trim().toLowerCase();
    const area = filters.area.value;
    const usable = filters.usable.value;
    const guidesOnly = filters.guides.checked;
    let shown = 0;
    for (const row of rows) {
      const d = byName.get(row.dataset.name);
      const ok = d && (!q || d.n.toLowerCase().includes(q) || d.s.toLowerCase().includes(q)) && (!area || d.a === area) && (!usable || d.u === usable) && (!guidesOnly || d.g);
      row.hidden = !ok;
      if (ok) shown++;
    }
    count.textContent = `${shown.toLocaleString()} framework${shown === 1 ? "" : "s"}`;
    // The usability filter already says what every row is; don't repeat it on each one.
    document.querySelector(".fw-list").classList.toggle("hide-usability", Boolean(usable));
    const next = new URLSearchParams();
    if (q) next.set("q", filters.q.value);
    if (area) next.set("area", area);
    if (usable) next.set("usable", usable);
    if (guidesOnly) next.set("guides", "1");
    history.replaceState(null, "", next.size ? `?${next}` : location.pathname);
  };
  filters.addEventListener("input", apply);
  filters.addEventListener("submit", (e) => e.preventDefault());
  if (params.size) apply();
}

// ---- symbol browser ----
const topics = document.querySelector(".topics[data-framework]");
if (topics) {
  let api;
  const loadApi = () => (api ??= fetch(`/api/${encodeURIComponent(topics.dataset.framework)}.json`).then((r) => r.json()));
  const line = (s) => `<div>${escapeHtml(s)}</div>`;
  const group = (title, items) => (items.length ? `<div class="group">${title}</div>${items.map(line).join("")}` : "");
  topics.addEventListener(
    "toggle",
    async (e) => {
      const d = e.target;
      if (!d.open || d.dataset.loaded) return;
      d.dataset.loaded = "1";
      const data = await loadApi();
      let html = "";
      if (d.dataset.class) {
        const c = data.classes.find((c) => c.n === d.dataset.class);
        if (!c) return;
        const meta = [c.s && `Inherits from ${c.s}`, c.p.length && `Conforms to ${c.p.join(", ")}`].filter(Boolean).join(" · ");
        html = (meta ? `<div class="meta">${escapeHtml(meta)}</div>` : "") + group("Properties", c.pr) + group("Class methods", c.cm) + group("Instance methods", c.im);
        if (!c.pr.length && !c.cm.length && !c.im.length) html += `<div class="meta">No methods listed. The framework may not load outside Apple's processes.</div>`;
      } else {
        const t = data.swift.find((t) => t.n === d.dataset.swift);
        if (!t) return;
        html = t.m.length ? group("Members", t.m) : `<div class="meta">No public members exported.</div>`;
      }
      d.insertAdjacentHTML("beforeend", `<div class="members">${html}</div>`);
    },
    true,
  );
  const filter = topics.querySelector(".filter");
  filter?.addEventListener("input", () => {
    const q = filter.value.trim().toLowerCase();
    for (const el of topics.querySelectorAll(".symlist details, .fnlist li")) {
      el.hidden = q && !el.textContent.toLowerCase().includes(q);
    }
  });
}

// ---- copy buttons ----
// Copy buttons: the code block they sit on, a fixed prompt, or a file fetched from the site.
const copied = (button) => {
  const label = button.dataset.label ?? (button.dataset.label = button.textContent);
  button.textContent = "Copied";
  setTimeout(() => (button.textContent = label), 1500);
};
for (const button of document.querySelectorAll("[data-copy]")) {
  button.addEventListener("click", async () => {
    await navigator.clipboard.writeText(button.closest(".sample").querySelector("pre").innerText);
    copied(button);
  });
}
for (const button of document.querySelectorAll("[data-copy-text]")) {
  button.addEventListener("click", async () => {
    await navigator.clipboard.writeText(button.dataset.copyText);
    copied(button);
  });
}
for (const button of document.querySelectorAll("[data-copy-url]")) {
  button.addEventListener("click", async () => {
    // Safari only allows a clipboard write after a fetch if it's given the pending text as a promise.
    const text = fetch(button.dataset.copyUrl).then((r) => (r.ok ? r.text() : Promise.reject(new Error(r.status))));
    try {
      await navigator.clipboard.write([new ClipboardItem({ "text/plain": text.then((t) => new Blob([t], { type: "text/plain" })) })]);
    } catch {
      await navigator.clipboard.writeText(await text);
    }
    copied(button);
  });
}
