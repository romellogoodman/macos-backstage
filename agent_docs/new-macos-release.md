# Auditing a new macOS release

Run on a Mac that has the new macOS installed (plus Xcode command line tools). Each step leaves something to review before the next.

1. `npm run extract` – re-reads every framework (≈1 min). Rewrites `data/frameworks/`, `data/index.json`, `data/os.json`, and adds `data/versions/<version>.json.gz`.
2. `npm run diff` – compares the two newest snapshots. Read `reports/<old>-to-<new>.md` first; it's the release audit. It also writes `data/changes/<new>.json`, which the site turns into the "What changed" pages and "New in" tags.
3. `npm run summarize -- --changed` – descriptions for new frameworks and ones that changed substantially, via Haiku through the `claude` CLI. Writes `data/summaries/<new>.jsonl` (newer files override `batch-*`). Use `--dry-run` first to see what it will do.
4. `npm run samples` – recompiles and checks every guide's sample against its `expect.json`. `✗` = broken, `⚠` = suspicious, `–` = known limited. For each guide whose sample passes, bump `tested:` in its front matter to the new version. For failures, fix the sample or rewrite the guide (mark `status: limited` if Apple locked it down). The MultitouchSupport frame warning is expected unless you touch the trackpad during the run.
5. `npm run build`, check `/changes/<new>/` and a few changed framework pages locally, then commit `data/`, `reports/` and any guide edits.

Don't commit `samples/*/output.txt` or anything else describing the machine (see CLAUDE.md).
