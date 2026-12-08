#!/bin/zsh
# Installed by mac-storage-cleanup's install-heartbeat.sh.
# Runs periodically via launchd. If free space on / drops below THRESHOLD_GB,
# clears known-regenerable caches/build-artifacts and prunes stale local
# Time Machine snapshots.
#
# Deliberately does NOT touch Trash: Trash can hold anything a person or an
# uninstaller staged there pending review (a real app, caught here once —
# see the mac-storage-cleanup README), unlike pure caches which are
# unambiguously regenerable. Emptying Trash is left to the user.
#
# Deliberately does NOT use Finder/osascript automation for anything either:
# that needs a one-time interactive Automation permission grant, and a
# background launchd job has no one at the keyboard to approve it — it
# would just hang at that step forever.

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

  # Dev-tool package/build caches: each is explicitly named "cache" by its
  # own tool and is re-downloaded or rebuilt on demand, so safe to wipe blind.
  rm -rf "$HOME/.npm/_npx/"* 2>/dev/null
  rm -rf "$HOME/.cache/uv/"* 2>/dev/null
  rm -rf "$HOME/.cache/codex-runtimes/"* 2>/dev/null
  rm -rf "$HOME/.codex/cache/"* 2>/dev/null
  rm -rf "$HOME/Library/Caches/Homebrew/"* 2>/dev/null
  rm -rf "$HOME/.gradle/caches/"* 2>/dev/null

  # Stale local Time Machine snapshots are the usual real cause of disk
  # staying full even after clearing caches above: when the backup
  # destination isn't reachable, macOS falls back to a local APFS snapshot
  # that pins old file blocks until it's deleted. Only prune snapshots
  # Time Machine itself created (com.apple.TimeMachine.*) — never the
  # com.apple.os.update-* ones, which are tied to a pending macOS update
  # and are left for the system to manage.
  /usr/bin/tmutil listlocalsnapshots / 2>/dev/null | grep '^com\.apple\.TimeMachine\.' | while read -r snap; do
    date_part="${snap#com.apple.TimeMachine.}"
    date_part="${date_part%.local}"
    /usr/bin/tmutil deletelocalsnapshots "$date_part" >> "$LOG" 2>&1
  done

  after_kb=$(df -k / | tail -1 | awk '{print $4}')
  after_gb=$(( after_kb / 1024 / 1024 ))
  echo "  -> Done. Avail now: ${after_gb}GB" >> "$LOG"
  osascript -e "display notification \"Freed up space, avail now ${after_gb}GB\" with title \"Disk Heartbeat\"" 2>/dev/null
fi
