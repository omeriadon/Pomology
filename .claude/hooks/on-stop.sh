#!/bin/bash
# Runs when Claude tries to stop. Exit 0 lets it stop; exit 2 sends it back with the output on stderr.
# Gives up after three failed tries in a row, so a check that can't be fixed doesn't loop forever.
cd "$CLAUDE_PROJECT_DIR" || exit 2

# Nothing changed since the last commit, so nothing to check.
if [ -z "$(git status --porcelain)" ]; then
	echo "No changes to check"
	exit 0
fi

tries_file="${TMPDIR:-/tmp}/pomology-check.tries"
log="${TMPDIR:-/tmp}/pomology-check.log"

if bash scripts/check.sh >"$log" 2>&1; then
	rm -f "$tries_file"
	echo "Checks passed"
	exit 0
fi

tries=$(($(cat "$tries_file" 2>/dev/null || echo 0) + 1))
echo "$tries" >"$tries_file"

if [ "$tries" -gt 3 ]; then
	rm -f "$tries_file"
	echo '{"systemMessage": "scripts/check.sh is still failing after three tries. Stopping anyway: run it yourself before merging."}'
	exit 0
fi

tail -n 40 "$log" >&2
echo "scripts/check.sh failed. Fix what it reports. Don't work around a failing check or edit the checks to pass." >&2
exit 2
