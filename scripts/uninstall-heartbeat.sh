#!/bin/zsh
# Removes the disk-space heartbeat installed by install-heartbeat.sh.

LABEL="com.$(whoami).diskheartbeat"
PLIST="$HOME/Library/LaunchAgents/${LABEL}.plist"

launchctl unload "$PLIST" 2>/dev/null || true
rm -f "$PLIST"
rm -f "$HOME/bin/disk-heartbeat.sh"

echo "Heartbeat uninstalled. (Log kept at ~/Library/Logs/disk-heartbeat.log if you want to review it; delete manually if not.)"
