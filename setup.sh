#!/bin/bash
# ============================================================================
# setup.sh - Initial setup for multi-agent system (Windows + WSL2)
# ============================================================================
set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

log_info()  { echo -e "${BLUE}[INFO]${NC}  $1"; }
log_ok()    { echo -e "${GREEN}[OK]${NC}    $1"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC}  $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

echo ""
echo "=========================================="
echo "  Multi-Agent System - Initial Setup"
echo "  (Windows + WSL2 optimized)"
echo "=========================================="
echo ""

# --- 1. OS / WSL2 Detection ---
OS="$(uname -s)"
IS_WSL2=false
if [ "$OS" = "Linux" ] && grep -qi "microsoft" /proc/version 2>/dev/null; then
    IS_WSL2=true
    log_info "WSL2 detected"
else
    log_info "Linux detected"
fi

if [ "$OS" != "Linux" ]; then
    log_error "This branch is optimized for Linux / WSL2. Detected: $OS"
    exit 1
fi

# --- 2. tmux ---
if command -v tmux &>/dev/null; then
    log_ok "tmux found: $(tmux -V)"
else
    log_warn "tmux not found. Installing..."
    sudo apt-get update && sudo apt-get install -y tmux
    log_ok "tmux installed: $(tmux -V)"
fi

# --- 3. Python 3 + venv ---
if command -v python3 &>/dev/null; then
    log_ok "Python3 found: $(python3 --version)"
else
    log_error "Python3 not found. Install: sudo apt-get install -y python3 python3-venv"
    exit 1
fi

if [ ! -d "$SCRIPT_DIR/.venv" ]; then
    log_info "Creating Python virtual environment..."
    python3 -m venv "$SCRIPT_DIR/.venv"
    log_ok "venv created"
fi

log_info "Installing PyYAML..."
"$SCRIPT_DIR/.venv/bin/pip" install -q PyYAML
log_ok "PyYAML installed"

# --- 4. File watcher (inotify-tools) ---
if command -v inotifywait &>/dev/null; then
    log_ok "inotifywait found"
else
    log_warn "inotifywait not found. Installing..."
    sudo apt-get install -y inotify-tools
    log_ok "inotify-tools installed"
fi

# Check inotify watch limit (common WSL2 issue)
if $IS_WSL2; then
    WATCH_LIMIT=$(cat /proc/sys/fs/inotify/max_user_watches 2>/dev/null || echo "0")
    if [ "$WATCH_LIMIT" -lt 65536 ]; then
        log_warn "inotify watch limit is low ($WATCH_LIMIT). Recommend increasing:"
        log_info "  echo 'fs.inotify.max_user_watches=524288' | sudo tee -a /etc/sysctl.conf"
        log_info "  sudo sysctl -p"
    else
        log_ok "inotify watch limit OK ($WATCH_LIMIT)"
    fi
fi

# --- 5. Claude Code CLI ---
if command -v claude &>/dev/null; then
    log_ok "Claude Code CLI found"
else
    log_warn "Claude Code CLI not found."
    if command -v npm &>/dev/null; then
        log_info "Install: npm install -g @anthropic-ai/claude-code"
    elif command -v npx &>/dev/null; then
        log_info "Or run directly: npx @anthropic-ai/claude-code"
    else
        log_warn "npm/npx not found. Install Node.js first:"
        log_info "  sudo apt-get install -y nodejs npm"
        log_info "  (or use nvm: https://github.com/nvm-sh/nvm)"
        log_info "Then: npm install -g @anthropic-ai/claude-code"
    fi
    log_info "After installing, run: claude --dangerously-skip-permissions"
    log_info "  -> Log in with your Anthropic account"
    log_info "  -> Accept 'Bypass Permissions'"
    log_info "  -> Type /exit to quit"
fi

# --- 6. Script permissions ---
chmod +x "$SCRIPT_DIR"/*.sh
chmod +x "$SCRIPT_DIR"/scripts/*.sh
log_ok "Script permissions set"

# --- 7. tmux mouse scroll ---
TMUX_CONF="$HOME/.tmux.conf"
if [ ! -f "$TMUX_CONF" ] || ! grep -q 'set -g mouse on' "$TMUX_CONF" 2>/dev/null; then
    log_info "Enabling tmux mouse support..."
    echo "set -g mouse on" >> "$TMUX_CONF"
    log_ok "tmux mouse enabled"
fi

# --- Done ---
echo ""
echo "=========================================="
echo -e "  ${GREEN}Setup Complete!${NC}"
echo "=========================================="
echo ""
echo "Next steps:"
echo "  1. Make sure Claude Code CLI is installed and authenticated"
echo "  2. Run: ./start.sh ~/your-project"
echo "  3. Connect to Mission Control: tmux attach -t control"
echo "  4. Give your first command!"
echo ""
echo "Queue/inbox files will be created in your project's .multi-agent/ directory"
echo "when you run start.sh."
echo ""
