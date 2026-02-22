#!/usr/bin/env bash
# scripts/agent_status.sh -- Show busy/idle status of all agents
#
# Auto-detects project from CWD or accepts --project flag.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SCRIPT_DIR/lib/agent_status.sh"
source "$SCRIPT_DIR/lib/find_workdir.sh"

# Parse optional --project flag
PROJECT_OVERRIDE=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --project|-p) PROJECT_OVERRIDE="$2"; shift 2 ;;
        *) shift ;;
    esac
done

if [ -n "$PROJECT_OVERRIDE" ]; then
    WORK_DIR="$(cd "$PROJECT_OVERRIDE" 2>/dev/null && pwd)/.multi-agent"
else
    WORK_DIR="$(find_work_dir)" || { echo "ERROR: No active project found. Use --project <path>"; exit 1; }
fi

# Read env.sh for session names and project info
SESSION_STATION=""
PROJECT_NAME=""
if [ -f "$WORK_DIR/env.sh" ]; then
    SESSION_STATION=$(grep 'SESSION_STATION=' "$WORK_DIR/env.sh" | sed 's/.*="//' | sed 's/"//')
    PROJECT_NAME=$(grep 'PROJECT_NAME=' "$WORK_DIR/env.sh" | sed 's/.*="//' | sed 's/"//')
fi

if [ -z "$SESSION_STATION" ]; then
    SESSION_STATION="station-$(basename "$(dirname "$WORK_DIR")")"
fi

# Read agents from settings
AGENTS=("commander" "crew1" "crew2" "crew3" "navigator")
if command -v python3 &>/dev/null && [ -f "$WORK_DIR/settings.yaml" ]; then
    mapfile -t AGENTS < <(python3 -c "
import yaml
with open('$WORK_DIR/settings.yaml') as f:
    data = yaml.safe_load(f)
for name in data.get('agents', {}):
    if name != 'mission-control':
        print(name)
" 2>/dev/null) || true
fi

state_label() {
    local rc="$1"
    case $rc in
        0) echo "稼働中" ;;
        1) echo "待機中" ;;
        2) echo "不在" ;;
    esac
}

echo ""
[ -n "$PROJECT_NAME" ] && echo "  Project: $PROJECT_NAME ($SESSION_STATION)"
echo ""
printf "%-12s %-10s %-42s %s\n" "Agent" "State" "Task ID" "Inbox"
printf "%-12s %-10s %-42s %s\n" "------------" "----------" "------------------------------------------" "-----"

PANE_BASE=$(tmux show-options -gv pane-base-index 2>/dev/null || echo 0)

for i in "${!AGENTS[@]}"; do
    agent="${AGENTS[$i]}"
    pane_idx=$((PANE_BASE + i))
    pane_target="${SESSION_STATION}:agents.${pane_idx}"

    agent_is_busy_check "$pane_target" && rc=0 || rc=$?
    pane_state=$(state_label "$rc")

    task_id="---"
    yaml_file="$WORK_DIR/queue/tasks/${agent}.yaml"
    if [ -f "$yaml_file" ] && command -v python3 &>/dev/null; then
        task_id=$(python3 -c "
import yaml
try:
    with open('$yaml_file') as f:
        data = yaml.safe_load(f) or {}
    task = data.get('task', data)
    print(task.get('task_id', '---'))
except: print('---')
" 2>/dev/null || echo "---")
    fi

    unread="-"
    inbox_file="$WORK_DIR/queue/inbox/${agent}.yaml"
    if [ -f "$inbox_file" ]; then
        unread=$(grep -c 'read: false' "$inbox_file" 2>/dev/null || echo "0")
    fi

    printf "%-12s %-10s %-42s %s\n" "$agent" "$pane_state" "$task_id" "$unread"
done

echo ""
