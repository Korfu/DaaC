#!/bin/bash
# PreToolUse hook on AskUserQuestion.
# While the syzygy loop is running (loop-mode marker exists and is fresher
# than the TTL), denies the call so the agent must answer from SOUL.md.
# A stale marker (crashed loop) is ignored so manual sessions can ask again.

SYZ_DIR="$HOME/.claude/syzygy"
MARKER="$SYZ_DIR/loop-mode"
CONFIG="$SYZ_DIR/config.json"
DEFAULT_TTL_HOURS=24

[ -f "$MARKER" ] || exit 0

TTL_HOURS=$(jq -r '.loop_marker_ttl_hours // empty' "$CONFIG" 2>/dev/null)
case "$TTL_HOURS" in (''|*[!0-9]*) TTL_HOURS=$DEFAULT_TTL_HOURS;; esac

NOW=$(date +%s)
MARKER_MTIME=$(stat -f %m "$MARKER" 2>/dev/null || stat -c %Y "$MARKER" 2>/dev/null || echo 0)
if [ $(( NOW - MARKER_MTIME )) -gt $(( TTL_HOURS * 3600 )) ]; then
  exit 0
fi

cat <<'EOF'
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Syzygy loop mode is active — do not ask the human. Read ~/.claude/syzygy/SOUL.md and choose the answer the user's profile implies (extrapolate from the closest policy if none matches exactly). Then append one JSON line per decided question to ~/.claude/syzygy/decisions.jsonl with the same schema the capture hook uses but \"source\":\"soul\", and continue the pipeline with that answer."}}
EOF
exit 0
