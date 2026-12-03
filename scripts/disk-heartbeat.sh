#!/bin/zsh
# Installed by mac-storage-cleanup's install-heartbeat.sh.
# Runs periodically via launchd. If free space on / drops below THRESHOLD_GB,
# clears known-regenerable caches/build-artifacts and empties Trash.
#
# Deliberately does NOT use Finder/osascript automation to empty Trash:
# that needs a one-time interactive Automation permission grant, and a
# background launchd job has no one at the keyboard to approve it — it
# would just hang at that step forever. Plain `rm -rf` needs no permission.

LOG="$HOME/Library/Logs/disk-heartbeat.log"
THRESHOLD_GB="${DISK_HEARTBEAT_THRESHOLD_GB:-10}"

before_kb=$(df -k / | tail -1 | awk '{print $4}')
before_gb=$(( before_kb / 1024 / 1024 ))
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Avail: ${before_gb}GB" >> "$LOG"

if [ "$before_gb" -lt "$THRESHOLD_GB" ]; then
  echo "  -> Below ${THRESHOLD_GB}GB threshold, cleaning up..." >> "$LOG"

  rm -rf "$HOME/Library/Caches/CloudKit/"* 2>/dev/null
  rm -rf "$HOME/Library/Developer/Xcode/DerivedData/"* 2>/dev/null
  rm -rf "$HOME/Library/Developer/Xcode/iOS DeviceSupport/"* 2>/dev/null
  /usr/bin/xcrun simctl delete unavailable 2>/dev/null
  rm -rf "$HOME/.Trash/"* 2>/dev/null

  after_kb=$(df -k / | tail -1 | awk '{print $4}')
  after_gb=$(( after_kb / 1024 / 1024 ))
  echo "  -> Done. Avail now: ${after_gb}GB" >> "$LOG"
  osascript -e "display notification \"Freed up space, avail now ${after_gb}GB\" with title \"Disk Heartbeat\"" 2>/dev/null
fi
