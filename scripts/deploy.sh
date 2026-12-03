#!/usr/bin/env bash
# Builds a game and publishes it to its place via Roblox Open Cloud (Place Publishing API).
#
# Usage: scripts/deploy.sh <game>
#
# Needs ROBLOX_API_KEY: an Open Cloud key with universe-places:write for the game.
# Put it in .env.local at the repo root (git-ignored), one line:
#   ROBLOX_API_KEY=...
# The universe and place ids come from games/<game>/game.toml (universe_id, place_id);
# UNIVERSE_ID / PLACE_ID env vars override them. Never commit or paste the key.
set -euo pipefail
cd "$(dirname "$0")/.."

game="${1:?usage: deploy.sh <game>}"
toml="games/$game/game.toml"
[ -f "$toml" ] || { echo "No $toml"; exit 1; }

if [ -f .env.local ]; then
	set -a
	# shellcheck disable=SC1091
	. ./.env.local
	set +a
fi

field() { sed -n "s/^$1 *= *\"\{0,1\}\([^\"]*\)\"\{0,1\} *$/\1/p" "$toml" | head -n1; }
UNIVERSE_ID="${UNIVERSE_ID:-$(field universe_id)}"
PLACE_ID="${PLACE_ID:-$(field place_id)}"
VERSION_TYPE="${VERSION_TYPE:-Published}"

: "${ROBLOX_API_KEY:?ROBLOX_API_KEY is not set (put it in .env.local)}"
[ -n "$UNIVERSE_ID" ] || { echo "universe_id missing in $toml"; exit 1; }
[ -n "$PLACE_ID" ] || { echo "place_id missing in $toml"; exit 1; }

scripts/build.sh "$game"
file="build/$game.rbxl"

url="https://apis.roblox.com/universes/v1/$UNIVERSE_ID/places/$PLACE_ID/versions?versionType=$VERSION_TYPE"
response="$(mktemp)"
for attempt in 1 2 3 4; do
	status=$(curl -sS -o "$response" -w '%{http_code}' -X POST "$url" \
		-H "x-api-key: $ROBLOX_API_KEY" \
		-H "Content-Type: application/octet-stream" \
		--data-binary "@$file")
	if [ "$status" = "200" ]; then
		echo "Published $game to place $PLACE_ID: $(cat "$response")"
		exit 0
	fi
	# 409 = Roblox is busy saving this place (often: the place is open in Studio
	# with Team Create on). Wait and retry a few times.
	if [ "$status" = "409" ] && [ "$attempt" -lt 4 ]; then
		echo "Roblox busy (409), retrying in 60s ($attempt/3)..."
		sleep 60
		continue
	fi
	break
done

echo "Open Cloud publish failed (HTTP $status): $(cat "$response")"
case "$status" in
	401) echo "Hint: the API key is wrong or disabled." ;;
	403) echo "Hint: the key lacks universe-places:write for this experience." ;;
	404) echo "Hint: universe_id / place_id in $toml do not match." ;;
	409) echo "Hint: close the place in Roblox Studio (Team Create) and try again." ;;
esac
exit 1
