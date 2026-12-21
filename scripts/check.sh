#!/usr/bin/env bash
# Every check that must pass before work is done. Runs at the end of each Claude turn
# (via .claude/hooks/on-stop.sh) and in CI (.github/workflows/check.yml).
# Keep it under ~2 minutes; slower checks go to CI.
cd "$(dirname "$0")/.." || exit 1
failed=()
run() { echo "== $*"; "$@" || failed+=("$*"); }

[ -d node_modules ] || run npm ci --no-audit --no-fund   # fresh clone (cloud/CI)
# Syntax-check every script (no linter in this repo).
for f in scripts/*.mjs extract/*.mjs; do node --check "$f" || failed+=("node --check $f"); done
# Guides must point at a framework in data/frameworks/. Unknown identifiers it lists are
# advisory (review by hand); only a crash fails.
run npm run check-guides
run npm run build       # static site -> dist/ (same command Vercel runs)
for f in dist/index.html dist/404.html dist/llms.txt dist/search.json; do
  [ -s "$f" ] || failed+=("build output missing: $f")
done

if [ ${#failed[@]} -gt 0 ]; then
  echo "FAILED:"; printf '  %s\n' "${failed[@]}"; exit 1
fi
echo "all checks passed"
