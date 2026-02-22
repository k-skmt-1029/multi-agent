#!/bin/bash
# ============================================================================
# setup.sh - Initial setup for multi-agent system (macOS / Linux)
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
echo "=========================================="
echo ""

# --- 1. OS Detection ---
OS="$(uname -s)"
case "$OS" in
    Darwin) log_info "macOS detected" ;;
    Linux)  log_info "Linux detected" ;;
    *)      log_error "Unsupported OS: $OS"; exit 1 ;;
esac

# --- 2. tmux ---
if command -v tmux &>/dev/null; then
    log_ok "tmux found: $(tmux -V)"
else
    log_warn "tmux not found. Installing..."
    if [ "$OS" = "Darwin" ]; then
        if command -v brew &>/dev/null; then
            brew install tmux
        else
            log_error "Homebrew not found. Install tmux manually: brew install tmux"
            exit 1
        fi
    else
        sudo apt-get update && sudo apt-get install -y tmux
    fi
    log_ok "tmux installed: $(tmux -V)"
fi

# --- 3. Python 3 + venv ---
if command -v python3 &>/dev/null; then
    log_ok "Python3 found: $(python3 --version)"
else
    log_error "Python3 not found. Please install Python 3.9+"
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

# --- 4. File watcher (fswatch for macOS, inotify-tools for Linux) ---
if [ "$OS" = "Darwin" ]; then
    if command -v fswatch &>/dev/null; then
        log_ok "fswatch found"
    else
        log_warn "fswatch not found. Installing..."
        if command -v brew &>/dev/null; then
            brew install fswatch
        else
            log_warn "Homebrew not found. Install fswatch manually for event-driven inbox. Falling back to polling."
        fi
    fi
else
    if command -v inotifywait &>/dev/null; then
        log_ok "inotifywait found"
    else
        log_warn "inotifywait not found. Installing..."
        sudo apt-get install -y inotify-tools
        log_ok "inotify-tools installed"
    fi
fi

# --- 5. Claude Code CLI ---
if command -v claude &>/dev/null; then
    log_ok "Claude Code CLI found"
else
    log_warn "Claude Code CLI not found."
    log_info "Install: npm install -g @anthropic-ai/claude-code"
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
