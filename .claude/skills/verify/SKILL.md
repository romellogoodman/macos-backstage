---
name: verify
description: Use after a change to macos-backstage, before saying it's done — runs the checks, builds the site, serves it locally and shows the changed page.
---

# Verify a change

1. Checks (same as the Stop hook and CI):
   ```sh
   bash scripts/check.sh      # npm ci if needed, node --check on scripts, check-guides, build, dist smoke
   ```
   Read the `check-guides` list: identifiers it prints are advisory, but a new one in a guide you edited usually means a typo or a symbol that isn't in `data/frameworks/<Name>.json`.
2. Serve the built site (static `dist/`; rebuild with `npm run build` after each change). Run in the background, stop it when done:
   ```sh
   npm run serve              # http://localhost:4321
   ```
3. Test data is committed: `data/frameworks/*.json`, `data/os.json`, `guides/*.md`, `samples/`. Don't run `npm run extract` (re-dumps this Mac's frameworks) unless the change is to extraction. `npm run samples [Name]` compiles and runs samples on this Mac and checks `expect.json`; use it only when a sample changed.
4. Exercise the change and show real output:
   ```sh
   curl -s localhost:4321/ | grep -o '<title>.*</title>'
   curl -s localhost:4321/frameworks/SkyLight/ | grep -o "<h1[^>]*>.*</h1>"   # guides render on their framework page
   curl -s localhost:4321/frameworks/SkyLight.md | head
   curl -s localhost:4321/llms.txt | head
   curl -s localhost:4321/api/SkyLight.json | head -c 300
   ```
   For visual changes, take a screenshot of the page (Chrome DevTools MCP or claude-in-chrome).
5. Try one thing that should fail, and show it does:
   ```sh
   curl -s -o /dev/null -w '%{http_code}\n' localhost:4321/frameworks/NoSuchFramework/   # expect 404
   ```
6. Report what you ran and what you saw. Production is backstage.romellogoodman.com on Vercel (never GitHub Pages); git-push deploys are off, and `vercel --prod` is denied here — leave deploys to Romello.
