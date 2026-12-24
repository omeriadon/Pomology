#!/bin/sh
# Every check that should pass before a change is done. Run from anywhere: scripts/check.sh
# Runs on a Mac or a fresh Ubuntu clone, and skips (and says so) any check whose tools aren't installed.
# Not included: Tools/check_quotes.py, which downloads every cited page and takes minutes. Run it by hand.
cd "$(dirname "$0")/.." || exit 1

failed=""
fail() { failed="$failed
  $1"; }
step() { echo "--- $1"; }

if command -v swiftformat >/dev/null 2>&1; then
	step "Formatting"
	swiftformat --lint . >&2 || fail "formatting (run swiftformat .)"
else
	echo "--- Formatting: skipped, swiftformat isn't installed"
fi

if command -v bun >/dev/null 2>&1; then
	[ -d Tools/node_modules ] || (cd Tools && bun install --frozen-lockfile >&2) || fail "bun install"
	step "Data"
	(cd Tools && bun run validate >&2) || fail "data validation"
	step "Data tests"
	(cd Tools && bun test >&2) || fail "data tests"
else
	fail "bun isn't installed, so the data can't be checked"
fi

step "Pomology Scores"
python3 Tools/unify_geekbench.py --verify >&2 || fail "Pomology Scores"

if command -v swiftc >/dev/null 2>&1; then
	step "Catalogue decoding"
	Tools/check_catalogue.sh >&2 || fail "catalogue decoding"
else
	echo "--- Catalogue decoding: skipped, swiftc isn't installed"
fi

# Symbols come from the Mac running the check. GitHub's runner may not know the newest ones, so CI skips this.
if [ "$(uname)" = "Darwin" ] && [ -z "${CI:-}" ]; then
	step "Symbols"
	swift Tools/check_symbols.swift >&2 || fail "symbols"
else
	echo "--- Symbols: skipped (needs a Mac outside CI)"
fi

if [ -n "$failed" ]; then
	echo "Checks failed:$failed" >&2
	exit 1
fi
echo "All checks passed"
