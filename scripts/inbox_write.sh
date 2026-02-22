#!/bin/bash
# inbox_write.sh -- Mailbox message write (with exclusive lock)
# Usage: bash scripts/inbox_write.sh <target_agent> <content> [type] [from]
#
# Finds .multi-agent/ by walking up from CWD or using MULTI_AGENT_WORK_DIR env var.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SCRIPT_DIR/lib/find_workdir.sh"

WORK_DIR="$(find_work_dir)" || exit 1

TARGET="$1"
CONTENT="$2"
TYPE="${3:-wake_up}"
FROM="${4:-unknown}"

INBOX="$WORK_DIR/queue/inbox/${TARGET}.yaml"
LOCKFILE="${INBOX}.lock"

if [ -z "$TARGET" ] || [ -z "$CONTENT" ]; then
    echo "Usage: inbox_write.sh <target_agent> <content> [type] [from]" >&2
    exit 1
fi

if [ ! -f "$INBOX" ]; then
    mkdir -p "$(dirname "$INBOX")"
    echo "messages: []" > "$INBOX"
fi

MSG_ID="msg_$(date +%Y%m%d_%H%M%S)_$$"
TIMESTAMP=$(date "+%Y-%m-%dT%H:%M:%S")

if command -v python3 &>/dev/null; then
    (
        flock -w 5 200 || exit 1
        python3 -c "
import yaml, sys, os, tempfile
try:
    with open('$INBOX') as f:
        data = yaml.safe_load(f)
    if not data:
        data = {}
    if not data.get('messages'):
        data['messages'] = []
    new_msg = {
        'id': '$MSG_ID',
        'from': '$FROM',
        'timestamp': '$TIMESTAMP',
        'type': '$TYPE',
        'content': '''$CONTENT''',
        'read': False
    }
    data['messages'].append(new_msg)
    if len(data['messages']) > 50:
        msgs = data['messages']
        unread = [m for m in msgs if not m.get('read', False)]
        read_msgs = [m for m in msgs if m.get('read', False)]
        data['messages'] = unread + read_msgs[-30:]
    tmp_fd, tmp_path = tempfile.mkstemp(dir=os.path.dirname('$INBOX'), suffix='.tmp')
    try:
        with os.fdopen(tmp_fd, 'w') as f:
            yaml.dump(data, f, default_flow_style=False, allow_unicode=True, indent=2)
        os.replace(tmp_path, '$INBOX')
    except:
        os.unlink(tmp_path)
        raise
except Exception as e:
    print(f'ERROR: {e}', file=sys.stderr)
    sys.exit(1)
" || exit 1
    ) 200>"$LOCKFILE"
else
    (
        flock -w 5 200 || exit 1
        cat >> "$INBOX" <<EOF
- id: $MSG_ID
  from: $FROM
  timestamp: "$TIMESTAMP"
  type: $TYPE
  content: "$CONTENT"
  read: false
EOF
    ) 200>"$LOCKFILE"
fi
