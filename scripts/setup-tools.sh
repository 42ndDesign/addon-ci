#!/usr/bin/env bash
# Install the addon toolchain at the versions CI uses, without sudo.
#
#   scripts/setup-tools.sh               everything, for local work
#   scripts/setup-tools.sh --typecheck   only LuaLS and the WoW API annotations (what CI adds)
#
# Installs into $ADDON_CI_TOOLS (default ~/.local/share/addon-ci) and links the commands into
# $ADDON_CI_BIN (default ~/.local/bin):
#   lua-language-server   LuaLS, the engine behind Ketho's VS Code "WoW API" extension
#   lua, luarocks         Lua 5.1 (the WoW client's version), via hererocks
#   luacheck              the linter CI runs
#   addon-python          a Python with lupa, for addons whose tests run Lua from Python
# and fetches Ketho's WoW API annotations into this checkout's vendor/ folder, where each
# addon's .luarc.json finds them through its .addon-ci link (see scripts/link.sh).
#
# Safe to re-run: each piece is skipped when the pinned version is already there.
set -euo pipefail

LUALS_VERSION="3.19.4"
# Ketho/vscode-wow-api commit whose Annotations/Core we use. Bump on purpose, then fix what it finds.
WOW_API_COMMIT="d0b5b51fac4c52c493371b9b18e66ce604ea4326"
FRAMEXML_COMMIT="2ffc9177b0e55a8a3f51baf47c2cfb0f54f685ee"
LUACHECK_VERSION="1.2.0-1"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOLS="${ADDON_CI_TOOLS:-$HOME/.local/share/addon-ci}"
BIN="${ADDON_CI_BIN:-$HOME/.local/bin}"
mode="${1:-all}"

mkdir -p "$TOOLS" "$BIN"

link() { ln -sfn "$1" "$BIN/$2"; }

# --- WoW API annotations ---------------------------------------------------------------
ann="$ROOT/vendor/wow-api"
if [ "$(cat "$ann/.commit" 2>/dev/null)" != "$WOW_API_COMMIT" ]; then
  echo "Fetching WoW API annotations @ ${WOW_API_COMMIT:0:7}"
  rm -rf "$ann" && mkdir -p "$ann"
  curl -fsSL "https://codeload.github.com/Ketho/vscode-wow-api/tar.gz/$WOW_API_COMMIT" \
    | tar -xz -C "$ann" --strip-components=2 "vscode-wow-api-$WOW_API_COMMIT/Annotations/Core"
  echo "$WOW_API_COMMIT" > "$ann/.commit"
fi

# FrameXML (SlashCmdList, Settings, UISpecialFrames, FauxScrollFrame_*, ...): a submodule of
# vscode-wow-api. Keep this at the commit WOW_API_COMMIT points it to:
#   gh api "repos/Ketho/vscode-wow-api/contents/Annotations/FrameXML?ref=$WOW_API_COMMIT" --jq .sha
fx="$ROOT/vendor/framexml"
if [ "$(cat "$fx/.commit" 2>/dev/null)" != "$FRAMEXML_COMMIT" ]; then
  echo "Fetching FrameXML annotations @ ${FRAMEXML_COMMIT:0:7}"
  rm -rf "$fx" && mkdir -p "$fx"
  curl -fsSL "https://codeload.github.com/NumyAddon/FramexmlAnnotations/tar.gz/$FRAMEXML_COMMIT" \
    | tar -xz -C "$fx" --strip-components=2 "FramexmlAnnotations-$FRAMEXML_COMMIT/Annotations"
  echo "$FRAMEXML_COMMIT" > "$fx/.commit"
fi

# --- LuaLS ------------------------------------------------------------------------------
luals="$TOOLS/luals-$LUALS_VERSION"
if [ ! -x "$luals/bin/lua-language-server" ]; then
  echo "Installing lua-language-server $LUALS_VERSION"
  case "$(uname -s)-$(uname -m)" in
    Linux-x86_64) plat=linux-x64 ;;
    Linux-aarch64) plat=linux-arm64 ;;
    Darwin-arm64) plat=darwin-arm64 ;;
    Darwin-x86_64) plat=darwin-x64 ;;
    *) echo "No LuaLS build for $(uname -s)-$(uname -m)" >&2; exit 1 ;;
  esac
  mkdir -p "$luals"
  curl -fsSL "https://github.com/LuaLS/lua-language-server/releases/download/$LUALS_VERSION/lua-language-server-$LUALS_VERSION-$plat.tar.gz" \
    | tar -xz -C "$luals"
fi
link "$luals/bin/lua-language-server" lua-language-server

[ "$mode" = "--typecheck" ] && exit 0

# --- Python (lupa) and Lua 5.1 + luarocks + luacheck ------------------------------------
venv="$TOOLS/venv"
if [ ! -x "$venv/bin/python" ]; then
  echo "Creating Python venv"
  python3 -m venv "$venv"
fi
"$venv/bin/pip" install -q --upgrade hererocks lupa
# A wrapper, not a link: a venv's python finds its packages only when run by its own path.
rm -f "$BIN/addon-python"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$venv/bin/python" > "$BIN/addon-python"
chmod +x "$BIN/addon-python"

lua="$TOOLS/lua51"
if [ ! -x "$lua/bin/lua" ]; then
  echo "Building Lua 5.1 + luarocks"
  "$venv/bin/hererocks" "$lua" -l 5.1 -r latest --no-readline >/dev/null
fi
if ! "$lua/bin/luarocks" show luacheck 2>/dev/null | grep -q "${LUACHECK_VERSION%-*}"; then
  echo "Installing luacheck $LUACHECK_VERSION"
  "$lua/bin/luarocks" install luacheck "$LUACHECK_VERSION" >/dev/null
fi
link "$lua/bin/lua" lua
link "$lua/bin/luarocks" luarocks
link "$lua/bin/luacheck" luacheck

echo "Tools ready in $TOOLS, commands linked in $BIN."
