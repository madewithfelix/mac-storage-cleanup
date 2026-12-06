#!/bin/zsh
# Removes the Time Machine auto-toggle LaunchDaemon installed by
# install-tm-auto-toggle.sh. Needs sudo, same as install did.

if [ "$(id -u)" -ne 0 ]; then
  echo "Run this with sudo: sudo bash $0" >&2
  exit 1
fi

REAL_USER="${SUDO_USER:-$(stat -f%Su /dev/console)}"
LABEL="com.${REAL_USER}.tmautotoggle"
PLIST="/Library/LaunchDaemons/${LABEL}.plist"

launchctl bootout "system/${LABEL}" 2>/dev/null || true
rm -f "$PLIST"
rm -f /usr/local/bin/tm-auto-toggle.sh

echo "tm-auto-toggle uninstalled. (Time Machine is left in whatever enabled/disabled state it was last in — run 'sudo tmutil enable' if you want it back on.)"
