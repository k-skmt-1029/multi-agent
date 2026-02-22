#!/bin/bash
# inbox_watcher.sh -- Watch for inbox changes and nudge agent
# Usage: bash scripts/inbox_watcher.sh <agent_id> <pane_target>
#
# Finds .multi-agent/ by MULTI_AGENT_WORK_DIR env var or walking up from CWD.

set -euo pipefail

AGENT_ID="${1:?Usage: inbox_watcher.sh <agent_id> <pane_target>}"
PANE_TARGET="${2:?Usage: inbox_watcher.sh <agent_id> <pane_target>}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SCRIPT_DIR/lib/find_workdir.sh"

WORK_DIR="$(find_work_dir)" || exit 1
INBOX="$WORK_DIR/queue/inbox/${AGENT_ID}.yaml"

# Ensure inbox exists
if [ ! -f "$INBOX" ]; then
    mkdir -p "$(dirname "$INBOX")"
    echo "messages: []" > "$INBOX"
fi

echo "[inbox_watcher] Watching $INBOX for $AGENT_ID -> $PANE_TARGET"

# Detect file watcher backend
if command -v fswatch &>/dev/null; then
    WATCHER="fswatch"
elif command -v inotifywait &>/dev/null; then
    WATCHER="inotifywait"
else
    echo "[inbox_watcher] WARNING: No file watcher found. Using polling." >&2
    WATCHER="poll"
fi

nudge_agent() {
    local unread=0
    if command -v python3 &>/dev/null; then
        unread=$(python3 -c "
import yaml
try:
    with open('$INBOX') as f:
        data = yaml.safe_load(f) or {}
    msgs = data.get('messages', [])
    print(sum(1 for m in msgs if not m.get('read', False)))
except: print(0)
" 2>/dev/null || echo "0")
    else
        unread=$(grep -c 'read: false' "$INBOX" 2>/dev/null || echo "0")
    fi

    if [ "$unread" -gt 0 ]; then
        echo "[inbox_watcher] $AGENT_ID has $unread unread messages, nudging..."
        tmux send-keys -t "$PANE_TARGET" "inbox${AGENT_ID##crew}" 2>/dev/null || true
        sleep 0.3
        tmux send-keys -t "$PANE_TARGET" Enter 2>/dev/null || true
    fi
}

case "$WATCHER" in
    fswatch)
        fswatch -1 "$INBOX" | while read -r _; do
            sleep 0.5
            nudge_agent
        done
        exec "$0" "$AGENT_ID" "$PANE_TARGET"
        ;;
    inotifywait)
        while true; do
            inotifywait -q -e modify "$INBOX" 2>/dev/null
            sleep 0.5
            nudge_agent
        done
        ;;
    poll)
        LAST_MOD=0
        while true; do
            sleep 3
            CURRENT_MOD=$(stat -f %m "$INBOX" 2>/dev/null || stat -c %Y "$INBOX" 2>/dev/null || echo "0")
            if [ "$CURRENT_MOD" != "$LAST_MOD" ]; then
                LAST_MOD="$CURRENT_MOD"
                nudge_agent
            fi
        done
        ;;
esac
