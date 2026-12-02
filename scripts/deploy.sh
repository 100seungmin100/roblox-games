#!/usr/bin/env bash
# Publishes build/<game>.rbxl to a place via Roblox Open Cloud (Place Publishing API).
# Usage: ROBLOX_API_KEY=... UNIVERSE_ID=... PLACE_ID=... scripts/deploy.sh <game>
# The API key needs the "universe-places" scope with write access for that universe.
set -euo pipefail
cd "$(dirname "$0")/.."

game="${1:?usage: deploy.sh <game>}"
: "${ROBLOX_API_KEY:?ROBLOX_API_KEY is not set}"
: "${UNIVERSE_ID:?UNIVERSE_ID is not set}"
: "${PLACE_ID:?PLACE_ID is not set}"
VERSION_TYPE="${VERSION_TYPE:-Published}"

file="build/$game.rbxl"
[ -f "$file" ] || scripts/build.sh "$game"

url="https://apis.roblox.com/universes/v1/$UNIVERSE_ID/places/$PLACE_ID/versions?versionType=$VERSION_TYPE"
response="$(mktemp)"
status=$(curl -sS -o "$response" -w '%{http_code}' -X POST "$url" \
	-H "x-api-key: $ROBLOX_API_KEY" \
	-H "Content-Type: application/octet-stream" \
	--data-binary "@$file")

if [ "$status" != "200" ]; then
	echo "::error::Open Cloud publish failed (HTTP $status): $(cat "$response")"
	exit 1
fi
echo "Published $game to place $PLACE_ID: $(cat "$response")"
