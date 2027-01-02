#!/usr/bin/env bash
# STAR ALTAR · concept-lab test runner (Lune 0.11.2)
# Usage: LUNE=/path/to/lune ./tests/run_all.sh [path-to-web-slice.html]
set -u
cd "$(dirname "$0")/.."
LUNE="${LUNE:-lune}"
SLICE="${1:-../../../downloads/overnight-mvp-playable.html}"
pass=0
fail=0
for f in tests/test_*.luau; do
  name="$(basename "$f")"
  if [ "$name" = "test_scripts_compile.luau" ]; then
    out="$("$LUNE" run "$f" "$SLICE" 2>&1)"
  else
    out="$("$LUNE" run "$f" 2>&1)"
  fi
  code=$?
  p=$(printf '%s\n' "$out" | grep -c '^PASS ')
  fl=$(printf '%s\n' "$out" | grep -c '^FAIL ')
  pass=$((pass + p))
  fail=$((fail + fl))
  printf '%-28s PASS %3d  FAIL %3d  (exit %d)\n' "$name" "$p" "$fl" "$code"
  if [ "$fl" -gt 0 ] || [ "$code" -ne 0 ]; then
    printf '%s\n' "$out" | grep -E '^(FAIL|.*error|.*Error)' | head -20
  fi
done
printf 'TOTAL: %d PASS / %d FAIL\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
