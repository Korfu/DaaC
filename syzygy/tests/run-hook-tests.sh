#!/bin/bash
# Fixture tests for syzygy hooks. Run: bash syzygy/tests/run-hook-tests.sh
# Uses a throwaway HOME so real user state is never touched.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
HOOKS="$HERE/../hooks"
FIX="$HERE/fixtures"
PASS=0; FAIL=0

check() { # check <name> <condition-result>
  if [ "$2" = "0" ]; then echo "PASS: $1"; PASS=$((PASS+1));
  else echo "FAIL: $1"; FAIL=$((FAIL+1)); fi
}

export HOME="$(mktemp -d)"
trap 'rm -rf "$HOME"' EXIT

# --- capture-decision ---
bash "$HOOKS/capture-decision.sh" < "$FIX/post-ask.json"
check "capture: exits 0" $?
[ -f "$HOME/.claude/syzygy/decisions.jsonl" ]; check "capture: log file created" $?
jq -e 'select(.question=="Which test runner?" and .answer=="vitest" and .source=="human" and (.options==["vitest","jest"]))' \
  "$HOME/.claude/syzygy/decisions.jsonl" >/dev/null; check "capture: record fields correct" $?
echo 'not json' | bash "$HOOKS/capture-decision.sh"
check "capture: garbage input still exits 0" $?

echo "---"
echo "$PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
