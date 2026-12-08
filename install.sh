#!/bin/sh
# Sets up Clawd for Claude Code (macOS, Linux, Windows/Git Bash).
#   ./install.sh               install / update
#   ./install.sh --uninstall   remove again
exec perl "$(dirname "$0")/host/install.pl" "$@"
