#!/bin/bash
# Runs on SessionStart. Copies config.template.json to ~/.claude/daac/config.json
# on first install so the user only needs to set local_base.

set -euo pipefail

CONFIG_FILE="$HOME/.claude/daac/config.json"

# Resolve plugin root from this script's location
PLUGIN_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TEMPLATE="$PLUGIN_ROOT/daac/config.template.json"

if [ ! -f "$CONFIG_FILE" ]; then
  mkdir -p "$HOME/.claude/daac"
  cp "$TEMPLATE" "$CONFIG_FILE"
  echo "daac plugin: config created at ~/.claude/daac/config.json"
  echo "  → Replace the example teams/repos and set local_base to where you clone your repos."
fi
