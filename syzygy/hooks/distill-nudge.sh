#!/bin/bash
# Stop hook. When undistilled decisions cross the threshold, blocks the stop
# once and instructs the agent to run syzygy:distill. The watermark advancing
# (and the stop_hook_active guard) prevents loops.

SYZ_DIR="$HOME/.claude/syzygy"
LOG_FILE="$SYZ_DIR/decisions.jsonl"
WATERMARK="$SYZ_DIR/.last-distill"
CONFIG="$SYZ_DIR/config.json"

INPUT=$(cat)
[ -f "$LOG_FILE" ] || exit 0
echo "$INPUT" | jq -e '.stop_hook_active == true' >/dev/null 2>&1 && exit 0

THRESHOLD=$(jq -r '.distill_nudge_threshold // empty' "$CONFIG" 2>/dev/null)
case "$THRESHOLD" in (''|*[!0-9]*) THRESHOLD=20;; esac

TOTAL=$(wc -l < "$LOG_FILE" | tr -d ' ')
DISTILLED=$(cat "$WATERMARK" 2>/dev/null)
case "$DISTILLED" in (''|*[!0-9]*) DISTILLED=0;; esac
PENDING=$(( TOTAL - DISTILLED ))

if [ "$PENDING" -ge "$THRESHOLD" ]; then
  jq -cn --arg n "$PENDING" \
    '{decision:"block", reason:("syzygy: \($n) undistilled decisions in ~/.claude/syzygy/decisions.jsonl. Invoke the syzygy:distill skill now to update SOUL.md, then stop.")}'
fi
exit 0
