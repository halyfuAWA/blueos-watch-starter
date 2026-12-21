#!/usr/bin/env bash
# Build every template (or the one you name) with blueos-pack.
#
#   tools/build.sh                     # all templates, debug
#   tools/build.sh watchface-round     # one template
#   MODE=release tools/build.sh        # release build
#   JAX=/path/to/jax tools/build.sh    # explicit toolchain
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
JAX="${JAX:-$HOME/.blueos-toolchain/bin/jax}"
MODE="${MODE:-debug}"
# jax verbs: `build` (debug output) and `release`.
case "$MODE" in
  debug|build) JAX_CMD=build ;;
  release)     JAX_CMD=release ;;
  *) echo "MODE must be debug or release (got: $MODE)" >&2; exit 2 ;;
esac

if [ ! -x "$JAX" ]; then
  echo "jax not found at $JAX — run tools/fetch-toolchain.sh first (or set JAX=)" >&2
  exit 1
fi

targets=()
if [ $# -gt 0 ]; then
  for name in "$@"; do targets+=("$ROOT/templates/$name"); done
else
  for d in "$ROOT"/templates/*/; do targets+=("${d%/}"); done
fi

fail=0
for t in "${targets[@]}"; do
  [ -f "$t/package.json" ] || { echo "skip $t (no package.json)" >&2; continue; }
  echo "== $(basename "$t") [$MODE]"
  log="$(mktemp)"
  ( cd "$t" && "$JAX" "$JAX_CMD" ) >"$log" 2>&1 || true
  # blueos-pack prints compile failures on stdout but can still exit 0 — check the log.
  if grep -q '^\[ERROR\]' "$log"; then
    grep '^\[ERROR\]' "$log" | head -5 >&2
    echo "   BUILD FAILED" >&2
    fail=1
  elif ! find "$t/dist" -name '*.rpk' 2>/dev/null | grep -q .; then
    echo "   BUILD FAILED: no .rpk produced" >&2
    tail -15 "$log" >&2
    fail=1
  else
    find "$t/dist" -name '*.rpk' -printf '   %p (%s bytes)\n' 2>/dev/null || true
  fi
  rm -f "$log"
done
exit "$fail"
