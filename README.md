# mac-storage-cleanup

A [Claude Code](https://claude.com/claude-code) skill that diagnoses why your Mac is
low on disk space and safely frees it up — known-regenerable caches and build
artifacts only, never your personal files. It explains what each thing is before
touching it, and can optionally install a background "heartbeat" that keeps your free
space above a threshold automatically.

Built out of a real "my MacBook is full" rescue session, including the lessons
learned the hard way (some shells alias `head` to something unrelated; emptying Trash
via Finder automation hangs forever in an unattended background job; a Google Drive
sync folder that looks like cache but absolutely is not).

## What it does

- Checks `df -h /` and walks through the usual suspects in order of typical impact:
  iCloud's CloudKit cache, Xcode DerivedData, iOS DeviceSupport, unused Simulator
  devices, general app caches, browser render caches, logs, Trash.
- Shows the size of each, explains what it is in plain language, and asks before
  deleting — it never silently deletes anything, and it never touches Downloads,
  Desktop, Documents, or an app's actual user data.
- Flags look-alikes that are *not* safe to delete (Google Drive's live sync
  database, macOS's sleep image, APFS local snapshots).
- Optionally installs a `launchd` background job that re-checks free space on a
  schedule and automatically clears the same confirmed-safe categories if it drops
  below a threshold — so you don't have to come back and do this by hand every time.

## Install

Copy this folder into your Claude Code skills directory:

```bash
git clone https://github.com/madewithfelix/mac-storage-cleanup.git ~/.claude/skills/mac-storage-cleanup
```

Then in Claude Code, just say your Mac is full / running low on storage / "storage
penuh" — the skill picks it up from there.

## Using the heartbeat standalone (no Claude Code needed)

The heartbeat scripts work on their own too:

```bash
bash scripts/install-heartbeat.sh          # defaults: 10GB threshold, checks every 30 min
bash scripts/install-heartbeat.sh 15 900   # custom: 15GB threshold, checks every 15 min
cat ~/Library/Logs/disk-heartbeat.log       # see what it's done
bash scripts/uninstall-heartbeat.sh         # remove it
```

## License

MIT
