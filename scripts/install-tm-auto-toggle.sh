#!/bin/zsh
# One-time setup: installs a root LaunchDaemon that watches /Volumes and
# enables Time Machine's automatic backups when the named backup disk is
# mounted, disables them when it isn't. Needs sudo once, here, because
# installing into /Library/LaunchDaemons and running `tmutil enable/disable`
# both require root — after this, it runs on its own forever, no more
# passwords needed.
#
# Usage: sudo bash install-tm-auto-toggle.sh [hdd_name]
#   hdd_name  the Time Machine destination disk's volume name as it shows
#             under /Volumes (default: read from `tmutil destinationinfo`)

set -e

if [ "$(id -u)" -ne 0 ]; then
  echo "Run this with sudo: sudo bash $0 [hdd_name]" >&2
  exit 1
fi

REAL_USER="${SUDO_USER:-$(stat -f%Su /dev/console)}"
SKILL_DIR="$(cd "$(dirname "$0")/.." && pwd)"

HDD_NAME="$1"
if [ -z "$HDD_NAME" ]; then
  HDD_NAME=$(tmutil destinationinfo 2>/dev/null | awk -F': ' '/^Name/{print $2; exit}')
fi
if [ -z "$HDD_NAME" ]; then
  echo "Couldn't auto-detect the Time Machine destination name. Pass it explicitly:" >&2
  echo "  sudo bash $0 \"Your Disk Name\"" >&2
  exit 1
fi

LABEL="com.${REAL_USER}.tmautotoggle"
SCRIPT_DEST="/usr/local/bin/tm-auto-toggle.sh"
PLIST="/Library/LaunchDaemons/${LABEL}.plist"

mkdir -p /usr/local/bin
sed "s/__HDD_NAME__/${HDD_NAME}/" "$SKILL_DIR/scripts/tm-auto-toggle.sh" > "$SCRIPT_DEST"
chmod +x "$SCRIPT_DEST"

launchctl bootout "system/${LABEL}" 2>/dev/null || true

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
        <string>${SCRIPT_DEST}</string>
    </array>
    <key>WatchPaths</key>
    <array>
        <string>/Volumes</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
</dict>
</plist>
EOF

chown root:wheel "$PLIST"
chmod 644 "$PLIST"

launchctl bootstrap system "$PLIST"

echo "Installed. Watching for disk \"${HDD_NAME}\" under /Volumes."
echo "Time Machine will auto-enable when it's connected, auto-disable when it's not."
echo "Log: /var/log/tm-auto-toggle.log"
echo "Uninstall any time with: sudo bash $SKILL_DIR/scripts/uninstall-tm-auto-toggle.sh"
