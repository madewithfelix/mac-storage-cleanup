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

if [ -d "/Volumes/${HDD_NAME}" ]; then
  /usr/bin/tmutil enable
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] ${HDD_NAME} connected -> Time Machine enabled" >> "$LOG"
else
  /usr/bin/tmutil disable
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] ${HDD_NAME} not connected -> Time Machine disabled" >> "$LOG"
fi
