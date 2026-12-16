#!/usr/bin/env bash
# Type-check an addon with LuaLS against the WoW API annotations: the same diagnostics Ketho's
# VS Code "WoW API" extension shows, without VS Code. Run from the addon's folder:
#
#   ~/projects/addon-ci/scripts/typecheck.sh
#
# The addon's .luarc.json (templates/luarc.json) loads the annotations through .addon-ci/: in CI
# that's the addon-ci checkout, locally a link to this repo that the script makes if missing.
# Fails when LuaLS reports anything at Warning or above.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
dir="${1:-.}"
cd "$dir"

if [ ! -f .luarc.json ]; then
  echo "No .luarc.json in $PWD. Copy templates/luarc.json from addon-ci." >&2
  exit 1
fi
if [ ! -e .addon-ci ]; then
  ln -s "$ROOT" .addon-ci
  echo "Linked .addon-ci -> $ROOT"
fi
if [ ! -d .addon-ci/vendor/wow-api ] || [ ! -d .addon-ci/vendor/framexml ]; then
  echo "WoW API annotations missing. Run $ROOT/scripts/setup-tools.sh (--typecheck in CI)." >&2
  exit 1
fi
if ! command -v lua-language-server >/dev/null; then
  echo "lua-language-server not on PATH. Run $ROOT/scripts/setup-tools.sh." >&2
  exit 1
fi

logs="$(mktemp -d)"
trap 'rm -rf "$logs"' EXIT
echo "Type-checking $PWD with lua-language-server $(lua-language-server --version)"
lua-language-server --check="$PWD" --checklevel=Warning --logpath="$logs" \
  --check_format=json --check_out_path="$logs/check.json" >/dev/null 2>&1 || true
if [ ! -f "$logs/check.json" ]; then
  echo "LuaLS wrote no results. Run it by hand to see why: lua-language-server --check=$PWD" >&2
  exit 1
fi

# One line per finding, file:line:col, sorted; as a GitHub annotation too when in Actions.
python3 - "$logs/check.json" "$PWD" <<'EOF'
import json, sys, urllib.parse, os
results, root = json.load(open(sys.argv[1])) or {}, sys.argv[2]  # [] when clean
gha = os.environ.get("GITHUB_ACTIONS") == "true"
rows = []
for uri, diags in results.items():
    path = os.path.relpath(urllib.parse.unquote(urllib.parse.urlparse(uri).path), root)
    for d in diags:
        s = d["range"]["start"]
        msg = " ".join(d["message"].split())
        rows.append((path, s["line"] + 1, s["character"] + 1, d.get("code", "?"), msg))
for path, line, col, code, msg in sorted(rows):
    print(f"{path}:{line}:{col}: [{code}] {msg}")
    if gha:
        print(f"::warning file={path},line={line},col={col},title=LuaLS {code}::{msg}")
print(f"{len(rows)} problem(s)." if rows else "No problems.")
sys.exit(1 if rows else 0)
EOF
