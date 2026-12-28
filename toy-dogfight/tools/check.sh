#!/usr/bin/env bash
# All checks. Tools: rojo, selene, luau-compile, luau-lsp, lune on PATH (or in $TOOLS_BIN).
set -euo pipefail
cd "$(dirname "$0")/.."
[ -n "${TOOLS_BIN:-}" ] && export PATH="$TOOLS_BIN:$PATH"
find src -name '*.luau' -print0 | while IFS= read -r -d '' f; do
  head -1 "$f" | grep -q -- '--!strict' || { echo "Not strict: $f"; exit 1; }
  luau-compile --binary "$f" > /dev/null || { echo "Syntax error in $f"; exit 1; }
done
echo "Compile OK"
if ! out=$(selene src 2>&1); then
  if echo "$out" | grep -q "base standard library"; then
    echo "LINT SKIPPED: selene could not download its Roblox library here; CI lints"
  else
    echo "$out"; exit 1
  fi
fi
mkdir -p build
rojo build default.project.json -o build/ToyDogfight.rbxl
if command -v luau-lsp > /dev/null; then
  rojo sourcemap default.project.json -o build/sourcemap.json
  types="${ROBLOX_TYPES:-build/globalTypes.d.luau}"
  [ -f "$types" ] || curl -sSfL --retry 5 --retry-delay 3 --retry-all-errors -o "$types" https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau
  luau-lsp analyze --definitions="$types" --sourcemap=build/sourcemap.json --no-strict-dm-types src
  echo "Types OK"
fi
for t in tests/*.luau; do
  echo "== $t"
  lune run "$t"
done
echo "All checks passed."
