#!/usr/bin/env bash
# Creates games/<name> from games/_template.  Usage: scripts/new-game.sh my-game "My Game"
set -euo pipefail
cd "$(dirname "$0")/.."

name="${1:?usage: new-game.sh <folder-name> [display name]}"
display="${2:-$name}"
[[ "$name" =~ ^[a-z0-9][a-z0-9-]*$ ]] || { echo "folder name must be kebab-case"; exit 1; }
[ ! -e "games/$name" ] || { echo "games/$name already exists"; exit 1; }

key="$(echo "$name" | tr 'a-z-' 'A-Z_')"
cp -R games/_template "games/$name"
sed -i.bak "s/\"name\": \"Template\"/\"name\": \"$display\"/" "games/$name/default.project.json"
sed -i.bak -e "s/^display_name = .*/display_name = \"$display\"/" -e "s/^deploy_key = .*/deploy_key = \"$key\"/" "games/$name/game.toml"
rm -f "games/$name"/*.bak
echo "Created games/$name. Deploy secrets: ${key}_UNIVERSE_ID, ${key}_PLACE_ID"
