# Backstage

Unofficial reference site for the ~2,500 private frameworks in macOS (`/System/Library/PrivateFrameworks`): every class, method, C function and Swift type, inferred one-line descriptions, and a handful of hand-written guides with tested sample code. Readers copy code from it, so accuracy and honest labelling matter more than coverage.

## Map

- `extract/` – macOS-only extraction: `dump.m` (ObjC runtime dumper), `extract.mjs` → `data/raw/` (ignored), `compact.mjs` → `data/frameworks/`
- `data/frameworks/*.json` – generated symbols, one file per framework. Never hand-edit; re-run extraction.
- `data/summaries/*.jsonl` – inferred descriptions/tags (written by a language model from symbol names only)
- `data/os.json` – macOS version/build the data came from
- `guides/<Framework>.md` + `samples/<Framework>/main.{swift,m,c}` – the tested guides
- `scripts/build.mjs` – the whole site generator: plain template strings, `marked` + `highlight.js`, writes `dist/` (ignored). No framework; keep it that way.
  It also writes the agent-facing files: `/llms.txt`, `/frameworks/llms.txt`, `/guides/llms.txt` and a `/frameworks/<Name>.md` twin of every framework page.
- `site/assets/` – hand-written `style.css` and `app.js` (search, filters, lazy symbol browser), copied into `dist/`

## Verify a change

- `npm run build` (≈3 s), then `npm run serve` and look at the affected pages on http://localhost:4321
- Sample code: `npm run samples [Name…]` compiles, runs and checks samples against their `expect.json` (macOS + Xcode tools only)

## Rules that always apply

- **Nothing about the machine that ran a tool gets committed**: no model, serial, hostname, home path, installed apps, permission states, device IDs or settings. Sample output (`samples/*/output.txt`) is gitignored; example output in guides uses placeholders.
- Every name shown as code must exist in `data/frameworks/<Framework>.json`. Label anything not tested ("inferred", "described from its name").
- Deploys go to Vercel (`backstage.romellogoodman.com`). Never GitHub Pages.

## More

- `agent_docs/guides.md` – how to add or change a guide and its sample
- `agent_docs/new-macos-release.md` – re-extracting, diffing and re-testing when a new macOS version ships

## Done

A change is done when `bash scripts/check.sh` passes; a Stop hook runs it at the end of each turn and sends failures back. Before saying a change works, follow the `verify` skill to exercise it for real.
