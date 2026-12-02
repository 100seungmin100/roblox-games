#!/usr/bin/env bash
# Installs the toolchain pinned in rokit.toml into ./.tools/bin (Linux x86_64, used by CI).
# Locally, prefer `rokit install`, which reads the same file.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN="${TOOLS_BIN:-$ROOT/.tools/bin}"
mkdir -p "$BIN"

version() { sed -n "s/^$1 *= *\"[^@]*@\(.*\)\"/\1/p" "$ROOT/rokit.toml"; }

fetch() { # name url
	local tmp
	tmp="$(mktemp -d)"
	curl -fsSL --retry 3 -o "$tmp/tool.zip" "$2"
	unzip -oq "$tmp/tool.zip" -d "$tmp"
	install -m 0755 "$tmp/$1" "$BIN/$1"
	rm -rf "$tmp"
	echo "installed $1 $("$BIN/$1" --version)"
}

V=$(version rojo);   fetch rojo   "https://github.com/rojo-rbx/rojo/releases/download/v$V/rojo-$V-linux-x86_64.zip"
V=$(version selene); fetch selene "https://github.com/Kampfkarren/selene/releases/download/$V/selene-$V-linux.zip"
V=$(version stylua); fetch stylua "https://github.com/JohnnyMorganz/StyLua/releases/download/v$V/stylua-linux-x86_64.zip"
V=$(version lune);   fetch lune   "https://github.com/lune-org/lune/releases/download/v$V/lune-$V-linux-x86_64.zip"

if [ -n "${GITHUB_PATH:-}" ]; then
	echo "$BIN" >> "$GITHUB_PATH"
fi
