#!/bin/zsh
# Installed by install-tm-auto-toggle.sh. Runs as root via a LaunchDaemon
# whenever something changes under /Volumes. Enables Time Machine's
# automatic backups when the named backup disk is mounted, disables them
# when it isn't — so macOS never falls back to a space-eating local
# snapshot just because the disk wasn't plugged in.
#
# tmutil enable/disable both require root, which is why this runs as a
# LaunchDaemon (root) rather than a per-user LaunchAgent.

HDD_NAME="${1:-__HDD_NAME__}"
LOG="/var/log/tm-auto-toggle.log"
STATE_FILE="/var/tmp/tm-auto-toggle.state"

# WatchPaths on /Volumes fires on any change there (another disk mounting,
# Time Machine's own snapshot activity, etc.), not just this one disk — so
# this can run several times a second for a single real plug/unplug event.
# Only act (and only log) when the connected/disconnected state actually
# changed since last run, instead of re-running tmutil and re-logging every
# single time the watcher fires.
if [ -d "/Volumes/${HDD_NAME}" ]; then
  current="connected"
else
  current="disconnected"
fi

previous=$(cat "$STATE_FILE" 2>/dev/null)
if [ "$current" = "$previous" ]; then
  exit 0
fi
echo "$current" > "$STATE_FILE"

if [ "$current" = "connected" ]; then
  /usr/bin/tmutil enable
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] ${HDD_NAME} connected -> Time Machine enabled" >> "$LOG"
else
  /usr/bin/tmutil disable
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] ${HDD_NAME} not connected -> Time Machine disabled" >> "$LOG"
fi
