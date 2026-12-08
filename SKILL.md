---
name: mac-storage-cleanup
description: Diagnoses why a Mac is low on disk space and safely frees it up by finding and clearing known-regenerable caches and build artifacts (iCloud CloudKit cache, Xcode DerivedData, iOS DeviceSupport, unused Simulator devices, browser caches, app logs, Trash) — explaining what each thing is and asking before deleting, never touching personal files. Also offers to install an optional background "heartbeat" that keeps free space above a threshold automatically, on a schedule, without asking every time. Use this whenever the user says their Mac/MacBook is full, running low on storage, "disk sekarat"/"storage penuh", out of space, needs to free up disk space, or asks what's eating their storage — even if they don't name a specific folder or use the word "cleanup."
---

# Mac Storage Cleanup

A Mac rarely runs out of space because of one big file. It's almost always a pile of
regenerable caches and build artifacts that nobody looks at until the disk is nearly
full. This skill finds those piles, explains each one in plain language, and only
deletes what's confirmed safe — then optionally sets up a background watcher so the
user doesn't have to come back and do this by hand next month.

Two ground rules for everything below:

1. **Never delete anything that isn't clearly a regenerable cache, build artifact, or
   log.** Anything in Downloads, Desktop, Documents, Mail, Photos, or an app's actual
   user data (documents, projects, databases) gets flagged and asked about
   individually — this skill's job is cache cleanup, not general file deletion.
2. **Show the size, explain what it is, and get a yes before deleting.** It's fine to
   ask once per category ("can I clear all of Xcode's DerivedData?") rather than
   file-by-file within an already-confirmed-safe category — but never delete silently.

## How to run this (ask once, up front)

Some users want to review every command before it touches their machine; others are
happy to have Claude just run things. Ask once at the start: "Mau aku jalanin langsung,
atau aku kasih command buat kamu copas sendiri ke Terminal?" Then stick with that mode
for the rest of the session. If Claude is running commands directly, it still needs to
report sizes and get a yes before each deletion — the rule above doesn't go away just
because Claude has Bash access.

## Step 1 — Diagnose

```bash
df -h /
```

Note the `Avail` column — that's the number to report back and to track as you clean
things up. `Used` staying flat while `Avail` moves around on its own (without anything
being deleted) usually means an APFS local snapshot or a macOS-managed file is growing
or shrinking in the background — see the "things to leave alone" section below before
chasing that.

## Step 2 — Find the candidates, in order of typical impact

Check these in order — in this kind of cleanup the first two or three usually account
for 80%+ of the win. For any "top N by size" listing, use `awk 'NR<=N'` instead of
piping through `head` — some users' shells have `head` aliased to something else
entirely (an HTTP tool, in one observed case), which breaks silently with a confusing
"unknown option" error instead of a missing-command error.

**iCloud CloudKit cache** — can balloon to multiple GB, especially after a burst of
iCloud sync activity (lots of uploads/downloads). Pure cache, rebuilds automatically.
```bash
du -sh ~/Library/Caches/CloudKit 2>/dev/null
```
Safe to clear entirely: `rm -rf ~/Library/Caches/CloudKit/*`

**Xcode DerivedData** — build cache, rebuilds on the next build. Only relevant if the
user has Xcode installed.
```bash
du -sh ~/Library/Developer/Xcode/DerivedData 2>/dev/null
```
Safe to clear entirely: `rm -rf ~/Library/Developer/Xcode/DerivedData/*`

**iOS DeviceSupport** — per-device debug symbols Xcode downloads for every physical
iPhone/iPad ever connected. This one is sneaky-large (10GB+ is common) because it just
keeps accumulating one folder per device/iOS-version pair, most of which the user will
never plug in again. Regenerates on demand when a device connects.
```bash
du -sh ~/Library/Developer/Xcode/iOS\ DeviceSupport 2>/dev/null
```
Safe to clear entirely: `rm -rf ~/Library/Developer/Xcode/iOS\ DeviceSupport/*`

**Unused Simulator devices** — devices for an iOS runtime that's no longer installed.
This is a targeted, always-safe prune (never deletes a device whose runtime still
exists), so no extra confirmation needed beyond the general go-ahead:
```bash
xcrun simctl delete unavailable
```
If `~/Library/Developer/CoreSimulator/Devices` is still large after that, list it and
ask before removing specific devices — a device with a live runtime might still be in
active use for testing.

**General app caches** — everything under `~/Library/Caches/*` not already covered
above. List the biggest ones and ask per-app-group before wiping (some apps rebuild
instantly, others re-download a lot on next launch, which the user may not want mid-day):
```bash
du -sh ~/Library/Caches/* 2>/dev/null | sort -rh | awk 'NR<=15'
```

**Browser cache (Chrome)** — safe to clear *only* these subfolders, which hold
rendering/extension caches, not user data:
`Service Worker`, `GPUCache`, `component_crx_cache`, `extensions_crx_cache`,
`GrShaderCache`, `ShaderCache`, `GraphiteDawnCache`. Never touch the `Default` or
`Profile N` folders themselves — those hold bookmarks, cookies, saved passwords, and
history. Quit Chrome first so files aren't in use:
```bash
osascript -e 'quit app "Google Chrome"'
find ~/Library/Application\ Support/Google/Chrome -maxdepth 2 -type d \( -name "Service Worker" -o -name "GPUCache" -o -name "component_crx_cache" -o -name "extensions_crx_cache" -o -name "GrShaderCache" -o -name "ShaderCache" -o -name "GraphiteDawnCache" \) -exec rm -rf {} +
```

**App logs** — usually low-impact (hundreds of MB, not GB) but harmless to clear:
```bash
du -sh ~/Library/Logs/* 2>/dev/null | sort -rh | awk 'NR<=10'
```

**Trash** — ask before doing this one, don't fold it into a general "clear all caches"
yes. Trash can hold anything: files the user actually deleted, but also things an
installer/uninstaller staged there pending review, or an app mid-update moved there
temporarily. It's not unambiguously regenerable the way a cache is, so confirm it
specifically ("mau aku kosongin Trash juga? isinya ada X item, Y size"):
```bash
rm -rf ~/.Trash/*
```

## Things that look like cache but are not — leave these alone

- **Google Drive's `DriveFS/<account-id>/` folder** (the long numeric ID, not
  `Logs/` or `Resources/` inside it) holds live sync-state SQLite databases
  (`mirror_metadata_sqlite.db`, `metadata_sqlite_db`, etc.) that Google Drive needs to
  track what's synced. Deleting these can break sync state. Only
  `~/Library/Application Support/Google/DriveFS/Logs/` is actual cache/log data safe
  to clear.
- **`/private/var/vm/sleepimage`** — macOS's hibernation image. System-managed, don't
  touch manually.
- **Local APFS snapshots** (`tmutil listlocalsnapshots /`) — two different kinds, with
  opposite advice:
  - `com.apple.os.update-*` snapshots are tied to pending macOS update prep. Leave
    these for the system to manage; it thins them automatically, including an
    aggressive auto-thin when free space gets critically low.
  - `com.apple.TimeMachine.*` snapshots are the real recurring offender. macOS
    creates one of these as a local fallback whenever Time Machine tries to back up
    and the destination disk isn't reachable. Each one pins the disk blocks of every
    file that existed at that moment — so deleting caches *afterward* doesn't actually
    free the space, because the snapshot still holds a reference to the old blocks.
    This is why `Avail` can stay flat (or even drop) right after clearing several GB
    of cache: check `tmutil listlocalsnapshots /` whenever that happens. These are
    safe to delete (`tmutil deletelocalsnapshots <date>`, no sudo needed for the
    owning user) — it only removes the local shadow copy, not any backup that
    actually completed on the external drive. If this keeps recurring, the real fix
    is making sure the Time Machine destination is reachable on its usual schedule
    (or turning automatic backups off until it is) — see Step 3, which also prunes
    these automatically.
- Anything in a Containers/Group Containers path that isn't literally a `Caches`
  subfolder.

## An aside worth mentioning once, not pushing

If the user has free room in iCloud, Google Drive, OneDrive, etc., moving a large
personal folder (not an app's working data) into that cloud storage and letting it
sync is a legitimate way to free local space, not just a cache trick. Mention it as an
option if they bring up having spare cloud storage — don't make it a required step of
the cleanup.

## Step 3 — Optional: install the background heartbeat

If the user wants ongoing protection instead of coming back every time the disk fills
up, this skill bundles a ready-to-run installer.

```bash
bash scripts/install-heartbeat.sh [threshold_gb] [interval_seconds]
```

Defaults: `threshold_gb=10`, `interval_seconds=1800` (30 min). Example — trigger
cleanup under 15GB, check every 15 minutes: `bash scripts/install-heartbeat.sh 15 900`.

What it does: copies `scripts/disk-heartbeat.sh` to `~/bin/`, writes a `launchd`
LaunchAgent plist to `~/Library/LaunchAgents/`, and loads it. From then on, every
`interval_seconds`, it checks `df`, and if `Avail` is under the threshold, it clears
CloudKit cache, DerivedData, iOS DeviceSupport, unavailable simulators, dev-tool
package/build caches (npx, uv, Codex runtimes, Homebrew downloads, Gradle caches —
anything a tool itself calls "cache" and rebuilds/re-downloads on demand), and any
stale `com.apple.TimeMachine.*` local snapshots (the usual real cause of a plateau —
see above) — logs what happened to `~/Library/Logs/disk-heartbeat.log`, and fires a
macOS notification.

**Why the dev-tool cache list exists:** once the CloudKit/Xcode/snapshot categories
are already empty, the heartbeat has nothing left to clean and `Avail` plateaus even
though real reclaimable space keeps piling up elsewhere — `~/.npm/_npx`, `~/.cache/uv`,
`~/.cache/codex-runtimes`, `~/.codex/cache`, `~/Library/Caches/Homebrew`,
`~/.gradle/caches` are all exactly that: tool-managed caches with no ambiguity about
safety, just never covered by the original category list. If the heartbeat plateaus
again on a machine with other dev tools installed (pnpm, cargo, go, Composer, etc.),
check `du -sh ~/.* ~/Library/Caches/* 2>/dev/null | sort -rh | awk 'NR<=20'` for the
next offender and add it the same way — a directory a tool itself names "cache" is
fair game without asking each time.

**The heartbeat deliberately never touches Trash.** An earlier version did
(`rm -rf ~/.Trash/*`), reasoning it was just as regenerable as the caches above — it
is not. In practice an app (Visual Studio Code) had been sitting in Trash pending
review, and the unattended heartbeat deleted it permanently before anyone looked.
Nothing in the categories above carries that risk; Trash uniquely does, because
anything can end up there. If disk space is still tight after the automatic
categories run, surface that to the user and let them decide about Trash themselves.

**Second implementation detail:** avoid any step that could need an interactive
permission prompt (e.g. driving Finder via `osascript`/AppleScript needs a one-time
Automation grant). A background `launchd` job has no one at the keyboard to approve
a dialog — it just hangs silently at that step forever. Both `rm -rf` and `tmutil`
need no such grant for paths/snapshots the running user owns.

Check it's working:
```bash
cat ~/Library/Logs/disk-heartbeat.log
```

Uninstall:
```bash
bash scripts/uninstall-heartbeat.sh
```

Make clear to the user before installing: this will run unattended and delete files
in the categories above without asking again each time. That's the point of it, but
say so explicitly so it's an informed yes, not a surprise later.

## Step 4 — Optional: auto-enable Time Machine only when its disk is connected

If the recurring cause (see above) is Time Machine falling back to local snapshots
because its destination disk isn't always plugged in, the real fix is making sure
automatic backups are only *attempted* while that disk is actually reachable. This
needs a tiny root-level watcher, because `tmutil enable`/`disable` both require root.

```bash
sudo bash scripts/install-tm-auto-toggle.sh ["Disk Name"]
```

This is the **one unavoidable sudo step** in this whole skill — installing a
LaunchDaemon into `/Library/LaunchDaemons` and toggling Time Machine both require
root, and Claude has no path to a user's password, by design. Tell the user plainly
that this one command needs to be run by them, in their own terminal, and that
everything else in this skill works without that. If the disk name is omitted, the
installer reads it from `tmutil destinationinfo`.

After this one-time setup, it's fully automatic: plugging the backup disk in enables
automatic backups, unplugging it disables them, logged to
`/var/log/tm-auto-toggle.log`. Uninstall the same way:
```bash
sudo bash scripts/uninstall-tm-auto-toggle.sh
```
