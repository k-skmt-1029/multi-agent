#!/usr/bin/env bash
# lib/agent_status.sh -- Agent busy/idle detection shared library
#
# Functions:
#   agent_is_busy_check <pane_target>   -> 0=busy, 1=idle, 2=pane absent

agent_is_busy_check() {
    local pane_target="$1"
    local pane_tail
    pane_tail=$(timeout 2 tmux capture-pane -t "$pane_target" -p 2>/dev/null | tail -5)

    if [[ -z "$pane_tail" ]]; then
        return 2
    fi

    # Idle checks (take priority)
    if echo "$pane_tail" | grep -qE '(\? for shortcuts|context left)'; then
        return 1
    fi
    if echo "$pane_tail" | grep -qE '^(>)\s*$'; then
        return 1
    fi

    # Busy markers
    if echo "$pane_tail" | grep -qiF 'esc to interrupt'; then
        return 0
    fi
    if echo "$pane_tail" | grep -qiE '(Working|Thinking|Planning|Sending|Compacting)'; then
        return 0
    fi

    return 1  # idle (default)
}
