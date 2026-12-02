#!/usr/bin/env bash
# Builds one game (or all) to build/<game>.rbxl.  Usage: scripts/build.sh [game]
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build

games=("$@")
if [ ${#games[@]} -eq 0 ]; then
	for dir in games/*/; do games+=("$(basename "$dir")"); done
fi

for game in "${games[@]}"; do
	rojo build "games/$game/default.project.json" --output "build/$game.rbxl"
done
