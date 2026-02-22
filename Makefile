.PHONY: setup start start-clean stop stop-all status help

# Usage: make start PROJECT=~/my-app
PROJECT ?=

help:
	@echo "Multi-Agent System"
	@echo ""
	@echo "  make setup                       - Initial setup (install dependencies)"
	@echo "  make start PROJECT=~/my-app      - Launch agents for a project"
	@echo "  make start-clean PROJECT=~/my-app - Clean start (reset queues + launch)"
	@echo "  make stop PROJECT=~/my-app       - Stop sessions for a project"
	@echo "  make stop-all                    - Stop ALL multi-agent sessions"
	@echo "  make status                      - Show agent status"
	@echo "  make list                        - List active sessions"
	@echo ""

setup:
	bash setup.sh

start:
	@if [ -z "$(PROJECT)" ]; then echo "ERROR: PROJECT required. Usage: make start PROJECT=~/my-app"; exit 1; fi
	bash start.sh --project $(PROJECT)

start-clean:
	@if [ -z "$(PROJECT)" ]; then echo "ERROR: PROJECT required."; exit 1; fi
	bash start.sh --project $(PROJECT) --clean

stop:
	@if [ -z "$(PROJECT)" ]; then \
		echo "ERROR: PROJECT required. Usage: make stop PROJECT=~/my-app"; \
		echo "       Or use 'make stop-all' to stop everything."; \
		exit 1; \
	fi
	@PROJECT_NAME=$$(basename $(PROJECT)); \
	echo "Stopping sessions for $$PROJECT_NAME..."; \
	tmux kill-session -t "control-$$PROJECT_NAME" 2>/dev/null || true; \
	tmux kill-session -t "station-$$PROJECT_NAME" 2>/dev/null || true; \
	echo "Done."

stop-all:
	@echo "Stopping all multi-agent sessions..."
	@tmux ls 2>/dev/null | grep -E '^(control-|station-)' | cut -d: -f1 | while read s; do tmux kill-session -t "$$s" 2>/dev/null || true; done
	@pkill -f inbox_watcher.sh 2>/dev/null || true
	@echo "All sessions stopped."

status:
	@bash scripts/agent_status.sh

list:
	@echo "Active multi-agent sessions:"
	@tmux ls 2>/dev/null | grep -E '^(control-|station-)' || echo "  (none)"
