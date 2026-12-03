#!/usr/bin/env bash
# Prints the folders CI should check, one per line, for the files changed since BASE.
# Usage: scripts/ci-plan.sh <base-ref> [head-ref]     (or: scripts/ci-plan.sh --all)
#
#   games/<id>/ changed            -> games/<id>
#   packages/genre-<t>/ changed    -> packages/genre-<t> + every game whose game.toml has template = "<t>"
#   other packages/<p>/ changed    -> packages/<p>
#   packages/common, scripts, tool config, workflows changed -> everything
#   only docs / other files        -> nothing (CI skips the check)
set -euo pipefail
cd "$(dirname "$0")/.."

all() {
	for d in games/*/ packages/*/; do echo "${d%/}"; done
	echo scripts
}

if [ "${1:-}" = "--all" ]; then
	all
	exit 0
fi

base="${1:?usage: ci-plan.sh <base-ref> [head-ref] | --all}"
head="${2:-HEAD}"
changed=$(git diff --name-only "$base...$head")

if echo "$changed" | grep -qE '^(packages/common/|scripts/|\.github/workflows/|rokit\.toml$|selene\.toml$|stylua\.toml$|\.styluaignore$)'; then
	all
	exit 0
fi

{
	echo "$changed" | sed -nE 's#^(games/[^/]+)/.*#\1#p'
	echo "$changed" | sed -nE 's#^(packages/[^/]+)/.*#\1#p'
	for t in $(echo "$changed" | sed -nE 's#^packages/genre-([^/]+)/.*#\1#p' | sort -u); do
		grep -lE "^template *= *\"$t\"" games/*/game.toml 2>/dev/null | xargs -r -n1 dirname
	done
} | sort -u | while read -r dir; do
	# Skip folders deleted by the change.
	[ -d "$dir" ] && echo "$dir"
done
exit 0
