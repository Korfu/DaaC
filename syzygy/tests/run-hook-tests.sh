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

# --- enforce-soul ---
SYZ="$HOME/.claude/syzygy"
mkdir -p "$SYZ"

# no marker → allow (exit 0, no deny output)
rm -f "$SYZ/loop-mode"
OUT=$(bash "$HOOKS/enforce-soul.sh" </dev/null)
check "enforce: no marker exits 0" $?
[ -z "$OUT" ]; check "enforce: no marker emits nothing" $?

# fresh marker → deny
touch "$SYZ/loop-mode"
OUT=$(bash "$HOOKS/enforce-soul.sh" </dev/null)
echo "$OUT" | jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null
check "enforce: fresh marker denies" $?
echo "$OUT" | jq -e '.hookSpecificOutput.permissionDecisionReason | test("SOUL.md")' >/dev/null
check "enforce: deny reason points to SOUL.md" $?

# stale marker (older than TTL) → allow
touch -t 202001010000 "$SYZ/loop-mode"
OUT=$(bash "$HOOKS/enforce-soul.sh" </dev/null)
[ -z "$OUT" ]; check "enforce: stale marker ignored" $?
rm -f "$SYZ/loop-mode"

# --- distill-nudge ---
rm -rf "$SYZ"; mkdir -p "$SYZ"

# below threshold → silent
printf '{"q":1}\n{"q":2}\n' > "$SYZ/decisions.jsonl"
OUT=$(echo '{}' | bash "$HOOKS/distill-nudge.sh")
[ -z "$OUT" ]; check "nudge: below threshold silent" $?

# at threshold (default 20, watermark 0) → block with distill instruction
for i in $(seq 1 20); do echo "{\"q\":$i}"; done > "$SYZ/decisions.jsonl"
OUT=$(echo '{}' | bash "$HOOKS/distill-nudge.sh")
echo "$OUT" | jq -e '.decision == "block" and (.reason | test("distill"))' >/dev/null
check "nudge: threshold crossed blocks with distill reason" $?

# watermark counts as distilled → silent again
echo "18" > "$SYZ/.last-distill"
OUT=$(echo '{}' | bash "$HOOKS/distill-nudge.sh")
[ -z "$OUT" ]; check "nudge: watermark respected" $?

# stop_hook_active → never re-fire
rm -f "$SYZ/.last-distill"
OUT=$(echo '{"stop_hook_active": true}' | bash "$HOOKS/distill-nudge.sh")
[ -z "$OUT" ]; check "nudge: no refire when stop_hook_active" $?

echo "---"
echo "$PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
