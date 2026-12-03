#!/bin/zsh
# Installs the disk-space heartbeat: copies disk-heartbeat.sh to ~/bin,
# writes a launchd LaunchAgent that runs it on an interval, and loads it.
#
# Usage: install-heartbeat.sh [threshold_gb] [interval_seconds]
#   threshold_gb     free-space floor in GB that triggers cleanup (default 10)
#   interval_seconds how often launchd runs the check (default 1800 = 30 min)

set -e

THRESHOLD_GB="${1:-10}"
INTERVAL_SECONDS="${2:-1800}"
SKILL_DIR="$(cd "$(dirname "$0")/.." && pwd)"
LABEL="com.$(whoami).diskheartbeat"
PLIST="$HOME/Library/LaunchAgents/${LABEL}.plist"

mkdir -p "$HOME/bin"
cp "$SKILL_DIR/scripts/disk-heartbeat.sh" "$HOME/bin/disk-heartbeat.sh"
chmod +x "$HOME/bin/disk-heartbeat.sh"

# Unload any previous version before rewriting, so re-running this script
# with new args (different threshold/interval) actually takes effect.
launchctl unload "$PLIST" 2>/dev/null || true

cat > "$PLIST" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${LABEL}</string>
    <key>ProgramArguments</key>
    <array>
        <string>/bin/zsh</string>
        <string>$HOME/bin/disk-heartbeat.sh</string>
    </array>
    <key>EnvironmentVariables</key>
    <dict>
        <key>DISK_HEARTBEAT_THRESHOLD_GB</key>
        <string>${THRESHOLD_GB}</string>
    </dict>
    <key>StartInterval</key>
    <integer>${INTERVAL_SECONDS}</integer>
    <key>RunAtLoad</key>
    <true/>
</dict>
</plist>
EOF

launchctl load "$PLIST"

echo "Installed. Checking every ${INTERVAL_SECONDS}s, cleaning up when free space drops below ${THRESHOLD_GB}GB."
echo "Log: ~/Library/Logs/disk-heartbeat.log"
echo "Uninstall any time with: bash $SKILL_DIR/scripts/uninstall-heartbeat.sh"
