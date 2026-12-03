#!/usr/bin/env bash
# Local replacement for CI. Runs, for the games that changed:
#   StyLua format check, Selene lint, Lune tests, Rojo build.
#
# Usage:
#   scripts/check.sh              games changed vs origin/main (committed + uncommitted)
#   scripts/check.sh <game>...    only these games
#   scripts/check.sh --all        every game and package
#
# If packages/ or scripts/ changed, every game is checked (they all depend on them).
# Tools: `rokit install` (reads rokit.toml), or scripts/install-tools.sh on Linux.
set -uo pipefail
cd "$(dirname "$0")/.."
[ -d .tools/bin ] && PATH="$PWD/.tools/bin:$PATH"

all_games() { for d in games/*/; do basename "$d"; done; }

games=()
check_common=0
if [ "${1:-}" = "--all" ]; then
	mapfile -t games < <(all_games)
	check_common=1
elif [ $# -gt 0 ]; then
	games=("$@")
else
	base=$(git merge-base HEAD origin/main 2>/dev/null || echo origin/main)
	changed=$( (git diff --name-only "$base"; git diff --name-only; git ls-files --others --exclude-standard) | sort -u)
	if [ -z "$changed" ]; then
		echo "Nothing changed vs origin/main."
		exit 0
	fi
	if echo "$changed" | grep -qE '^(packages/|scripts/|rokit\.toml|selene\.toml|stylua\.toml)'; then
		mapfile -t games < <(all_games)
		check_common=1
	else
		mapfile -t games < <(echo "$changed" | sed -n 's#^games/\([^/]*\)/.*#\1#p' | sort -u)
	fi
fi

paths=()
for g in "${games[@]}"; do
	[ -d "games/$g" ] || { echo "No such game: games/$g"; exit 1; }
	paths+=("games/$g")
done
[ "$check_common" = 1 ] && paths+=("packages")
if [ ${#paths[@]} -eq 0 ]; then
	echo "No game files changed; nothing to check."
	exit 0
fi

echo "Checking: ${paths[*]}"
failed=()
step() { # name, command...
	local name="$1"
	shift
	echo
	echo "== $name"
	if "$@"; then echo "   ok"; else failed+=("$name"); fi
}

step "Format (StyLua)" stylua --check "${paths[@]}"
step "Lint (Selene)" selene "${paths[@]}"
filters=("${games[@]}")
[ "$check_common" = 1 ] && filters=("")
for f in "${filters[@]}"; do
	if [ -n "$f" ]; then
		step "Test (Lune) $f" lune run scripts/test "games/$f/"
	else
		step "Test (Lune) all" lune run scripts/test
	fi
done
for g in "${games[@]}"; do
	step "Build (Rojo) $g" scripts/build.sh "$g"
done

echo
if [ ${#failed[@]} -gt 0 ]; then
	echo "FAILED: ${failed[*]}"
	echo "Fix formatting with: stylua ${paths[*]} (repeat until --check passes)"
	exit 1
fi
echo "All checks passed."
