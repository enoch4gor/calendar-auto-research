#!/bin/bash
# Calendar Auto Research — Universal Wrapper
# Works with any AI agent CLI. Configure YOUR_AGENT_CMD below.
#
# Usage:
#   ./run.sh                    # Run once
#   crontab: */5 * * * * /path/to/run.sh >> /tmp/cal-research.log 2>&1

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# ─── Configuration ───────────────────────────────────────────────
# Uncomment ONE of these or set your own agent command:

# Claude Code:
# AGENT_CMD="claude -p"

# Openclaw:
# AGENT_CMD="openclaw run --prompt"

# Custom agent:
# AGENT_CMD="your-agent --prompt"

# ─── Detection ───────────────────────────────────────────────────
OUTPUT=$("$SCRIPT_DIR/detect.sh" 2>/dev/null)

if [ -z "$OUTPUT" ]; then
  echo "[$(date)] No new events."
  exit 0
fi

echo "[$(date)] Found events, starting research..."

# ─── Feed to AI Agent ────────────────────────────────────────────
PROMPT=$(cat "$SCRIPT_DIR/research-prompt.md")
FULL_PROMPT="$PROMPT

--- DETECTED EVENTS ---
$OUTPUT"

if [ -z "${AGENT_CMD:-}" ]; then
  echo "ERROR: No AGENT_CMD configured. Edit run.sh or set AGENT_CMD env var."
  echo "Detected events:"
  echo "$OUTPUT"
  exit 1
fi

echo "$FULL_PROMPT" | $AGENT_CMD

echo "[$(date)] Done."
