#!/bin/bash
# PostToolUse hook on AskUserQuestion.
# Appends one JSONL record per answered question to ~/.claude/syzygy/decisions.jsonl.
# Must never block the user's flow: always exits 0, even on its own errors.

INPUT=$(cat)
LOG_DIR="$HOME/.claude/syzygy"
LOG_FILE="$LOG_DIR/decisions.jsonl"

{
  mkdir -p "$LOG_DIR"
  echo "$INPUT" | jq -c '
    . as $root
    | ($root.tool_response.answers // {}) as $answers
    | ($root.tool_input.questions // [])[]
    | {
        ts: (now | todate),
        cwd: $root.cwd,
        session: $root.session_id,
        question: .question,
        header: .header,
        options: [(.options // [])[].label],
        answer: ($answers[.question] // null),
        source: "human"
      }
  ' >> "$LOG_FILE"
} 2>/dev/null

exit 0
