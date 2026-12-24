---
name: verify
description: Check that a change to Pomology's catalogue, schemas or tools works, from a fresh clone with no screen. Use before calling any data or tooling change done.
---

# Verify a change

This covers the catalogue and the tools. For Swift, follow Swift changes in `AGENTS.md`, which builds and renders previews through the Xcode MCP. Where that isn't available, such as a cloud session, say plainly that the Swift is unverified and what to look at in Xcode.

## From a fresh clone

1. `cd Tools && bun install --frozen-lockfile`
2. `scripts/check.sh` from the repo root. It must end with "All checks passed". On Linux it skips the formatting, decoding and symbol checks if their tools are missing; on a Mac nothing should be skipped.

## For each change

1. **Exercise the change.** Open the new or edited record and run the check that reads it.
   - New or changed spec: `cd Tools && bun run unknowns` and confirm the property shows the `null` count you expect, with no `false` where the value is unknown.
   - New device or event: confirm the count line from `bun run validate` went up by what you added.
   - Change to a model file: `Tools/check_catalogue.sh`, which decodes everything with the app's own code.
2. **Try something that should fail.** Break one value you changed on purpose (a wrong type, or `false` where it should be `null`), run `cd Tools && bun run validate`, and confirm it reports an error. Then put the value back by editing it, and run validate again to confirm it's clean. If the break isn't caught, the check isn't covering your change: say so.
3. **Show the output.** Paste the end of `scripts/check.sh` and anything from steps 1 and 2 that backs up the claim. Don't write "checks pass" without it.

Don't run `Tools/check_quotes.py` here (it takes minutes) unless the change adds or edits quotes.
