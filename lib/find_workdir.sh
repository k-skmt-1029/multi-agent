#!/usr/bin/env bash
# lib/find_workdir.sh -- Auto-discover .multi-agent/ work directory
#
# Walks up from CWD (or given path) looking for .multi-agent/env.sh
# This is similar to how git finds .git/
#
# Usage:
#   source lib/find_workdir.sh
#   WORK_DIR=$(find_work_dir)

find_work_dir() {
    local start_dir="${1:-$PWD}"
    local dir="$start_dir"

    while [ "$dir" != "/" ]; do
        if [ -f "$dir/.multi-agent/env.sh" ]; then
            echo "$dir/.multi-agent"
            return 0
        fi
        dir="$(dirname "$dir")"
    done

    # Fallback: check MULTI_AGENT_WORK_DIR env var
    if [ -n "${MULTI_AGENT_WORK_DIR:-}" ] && [ -d "$MULTI_AGENT_WORK_DIR" ]; then
        echo "$MULTI_AGENT_WORK_DIR"
        return 0
    fi

    echo "ERROR: .multi-agent/ not found. Run start.sh --project <path> first." >&2
    return 1
}
