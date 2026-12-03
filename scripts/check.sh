#!/usr/bin/env bash
# Runs every check on the given folders: selene -> stylua --check -> lune tests -> rojo build.
# Usage: scripts/check.sh games/potion-tycoon packages/common ...
# With no arguments checks everything. Runs all steps, then fails if any failed.
set -uo pipefail
cd "$(dirname "$0")/.."

dirs=("$@")
if [ ${#dirs[@]} -eq 0 ]; then
	mapfile -t dirs < <(bash scripts/ci-plan.sh --all)
fi
echo "Checking: ${dirs[*]}"

failed=()
step() { # name command...
	local name="$1"
	shift
	echo "::group::$name"
	if "$@"; then
		echo "::endgroup::"
	else
		echo "::endgroup::"
		echo "::error::$name failed"
		failed+=("$name")
	fi
}

# selene skips scripts/ (selene.toml excludes it).
lint=()
for d in "${dirs[@]}"; do [ "$d" != scripts ] && lint+=("$d"); done
[ ${#lint[@]} -gt 0 ] && step "Lint (Selene)" selene "${lint[@]}"

step "Format (StyLua)" stylua --check "${dirs[@]}"

for d in "${dirs[@]}"; do
	if [ -d "$d/tests" ]; then
		step "Test (Lune) $d" lune run scripts/test "$d/"
	fi
done

for d in "${dirs[@]}"; do
	case "$d" in
	games/*) step "Build (Rojo) $d" bash scripts/build.sh "${d#games/}" ;;
	esac
done

if [ ${#failed[@]} -gt 0 ]; then
	echo "Failed: ${failed[*]}"
	exit 1
fi
echo "All checks passed."
