# Changelog

All notable changes. Downloads: [Releases](https://github.com/swarlex/SwarlexManager/releases).

## Unreleased
### Fixed
- *Install Apps* showed Chrome and Firefox as not installed when they came from their own websites:
  winget leaves out apps it cannot match to its packages. Windows' own list of installed programs counts
  as well now.

### Changed
- *Install Apps* lists the apps in two columns, so the whole menu fits a normal window without scrolling
  up to see its top. Search shows the first 12 matches - type more of the name to narrow it down.

## 1.5.0
Search in Install Apps, and PC Tools for disk space and sign-in programs.

### Added
- *Install Apps > [S] Search* finds any app in the winget source by name and installs the ones you pick.
- *[9] PC Tools > Cleanup* shows how much space temp files (older than a day), browser caches (Chrome,
  Edge, Brave, Opera, Vivaldi, Firefox), crash dumps and error reports, and the Recycle Bin take, and
  frees what you pick after one confirmation. Files in use are skipped and links are never followed. It
  only runs without administrator rights: it cleans your own folders, and elevated it could be tricked
  into deleting files elsewhere.
- *[9] PC Tools > Startup Apps* lists the programs that start at sign-in and switches them on or off the
  way Task Manager does - nothing is deleted. Programs set for all users need Swarlex as administrator.

## 1.4.0
A new *Install Apps* menu, and a main menu that only shows what needs you.

### Added
- *[5] Install Apps* installs common apps from winget in one go: 7-Zip, WinRAR, VLC, Chrome, Firefox,
  Brave, Discord, Spotify, Steam, Notepad++, VS Code, Everything, ShareX, OBS Studio, qBittorrent and
  PowerToys. Apps already installed are marked; installers that need administrator rights can be tried
  again elevated with one Windows prompt, as in App Updater.

### Changed
- The main menu no longer lists eight status rows. It shows only what needs attention (Vencord not patched,
  Spicetify not applied, Millennium damaged, updates ready) - or one line saying all is well. What you
  switched off yourself (Uninject, Restore Spotify) is not flagged. The full status stays in each menu.
- The main menu opens faster: it no longer lists the running processes.
- Main menu numbers: *[5] Install Apps* is new, so Backup is now [6], Repair [7] and Settings [8].

## 1.3.2
### Fixed
- After an update round, *App Updater* scanned every app again before the next screen appeared - on a PC
  where winget's catalogue refresh fails that took 10 seconds with no sign of life, so Enter seemed to do
  nothing. The list it already has is shown at once now.
- The scan for updates shows a spinner and the seconds passed instead of a still line.

## 1.3.1
*App Updater* handles installers that need administrator rights, and every screen stays centred.

### Added
- *App Updater* offers to try again as administrator (one Windows prompt for all of them) when an
  installer failed for lack of rights - MSI installers such as GitHub CLI or Python Launcher, and apps
  installed for all users.

### Fixed
- *App Updater* counted apps that winget cannot update ("no applicable update", they update themselves)
  as failures; they are now listed as skipped.
- winget's "Failed in attempting to update the source" note was shown before every app; it is shown once.
- Long installer output and summaries were cut off with `~` past the window edge; they now wrap inside
  the card.
- Menus were not centred in windows wider than about 155 columns, and App Updater kept the position of
  the window size it started with.

## 1.3.0
Updates are now signed, Vencord and Spicetify can come back by themselves after an app update, and the
command line grew.

### Added
- **Signed updates.** Swarlex only installs an update of itself that is signed with the maintainer's key
  (`Swarlex-Manager.bat.sig` in the release). The SHA-256 alone came from the same release as the file, so
  it could not stop a release published by someone who had taken over the GitHub account.
- *Settings > [A] Auto Re-Patch*: at sign-in Swarlex quietly puts Vencord and Spicetify back when a
  Discord or Spotify update removed them. What you uninjected or restored yourself stays off.
- Command line: `autopatch`, `status` (what is installed, patched and running, as `key=value` lines),
  `--version`, `--help`, and `--silent` after a command for scripts and scheduled tasks.
- *Discord > [7] Vesktop* (shown when Vesktop is installed) makes Vesktop load the Vencord build Swarlex
  makes, so your userplugins work there too - and switches it back.

### Changed
- Spicetify and Marketplace are installed from pinned releases whose SHA-256 is checked before anything
  is unpacked, instead of running whatever install script is on their `main` branch at that moment.
  Newer Spicetify versions still arrive through *[2] Update Spicetify*.

### Fixed
- Command-line runs without a keyboard (scheduled tasks, piped input) did not wait for Discord and
  Spotify to close before patching, because `timeout` fails when input is redirected.
- *Uninject* also restores the older Discord folder an update leaves behind. A patched one left there made
  Repair report "update removed Vencord" and patch Discord again.
- After *Restore Spotify*, Repair no longer puts Spicetify back once Spotify has updated itself.
- Swarlex did not reopen after updating itself or an app when its folder name contained `&`.
- *App Updater* could wait forever, unseen, on winget's first-run agreement prompt.

## 1.2.0
### Added
- Backups include what Spicetify Marketplace installed (themes, extensions, snippets). Marketplace keeps them
  in Spotify's own browser database, which backups left out, so they did not come back after a restore.
- *Restore Profile* lists the backups on the Desktop, in Downloads and in Documents, newest first, and lets
  you pick one; a backup copied from another PC no longer has to be moved to the Desktop first.

### Fixed
- *Update Guard* never finished locking Spotify updates: it always ended with "The Update folder is in use".
- *App Updater* reported apps as updated when the installer had finished without changing the version; it
  now checks the installed version afterwards and says what went wrong, in plain words, when winget fails.
- *App Updater* skips Spotify while Update Guard is on (the lock also stops Spotify's own installer) and
  says so, instead of reporting it as updated.
- *App Updater* found no updates when winget printed its table in another language than English.
- Backups go to the Desktop Explorer shows, also when it is on OneDrive or has a translated name.
- *What's new* in *Settings > [8] Swarlex Update* no longer shows a stray `*` after italic text.

## 1.1.9
### Changed
- Releases are published the way SwarlexBattery's are: from a release branch merged into `main` by pull
  request, by the maintainer, with the notes from this changelog. Each release is scanned on VirusTotal by
  GitHub Actions, and the release notes link to the scans (once the repository has its VirusTotal key).
- *Settings > [8] Swarlex Update* shows only the changes in "What's new", not the download line or the scan
  links under them.

## 1.1.8
Faster start and faster menus.

### Changed
- The update check at start reads the latest version with Windows' built-in `curl` and only starts PowerShell
  when there is something to install - about 0.2 s saved on every start.
- Git, Node.js, pnpm and the Spicetify CLI are looked up once per session instead of on every visit to the
  Discord and Spotify menus.

## 1.1.7
Restoring a backup makes your setup active again, on this PC or a new one.

### Added
- When the backup has Millennium add-ons but Millennium is not installed, Restore offers to install it.

### Fixed
- Spicetify is applied right after a restore, so the restored themes and extensions show up in Spotify.
- Spotify's location and Spicetify's backup info keep this PC's values instead of those of the PC the backup
  was made on, which stopped Spicetify from applying.
- Userplugins in a backup restored before Vencord is set up are no longer skipped: they are kept and put in
  place by *Discord > Patch Discord*.

## 1.1.6
### Fixed
- "pnpm is not installed and could not be installed automatically" on PCs without pnpm. Node.js also installs
  `npm.ps1`, which Swarlex picked and could not start; it now always runs the real program. The same fix
  covers `pnpm install` when pnpm itself came from npm.

### Added
- If npm cannot install pnpm, Swarlex installs it with `winget` instead.

## 1.1.5
### Changed
- The repository is now [swarlex/SwarlexManager](https://github.com/swarlex/SwarlexManager). Update checks
  follow a renamed repository by themselves, so older copies keep finding new versions.

## 1.1.4
### Changed
- Auto-Update installs a new version the first time Swarlex is opened after its release; before, one start
  noticed it and the next one installed it. The check is silent and skipped when you are offline.

### Fixed
- Release notes in *Swarlex Update* no longer show markdown leftovers or the checksum line, and the update
  message fits the window.

## 1.1.3
### Fixed
- "Could not reach GitHub: (403) Forbidden". The GitHub API allows only 60 calls an hour per internet
  address; update checks now read the version from the normal GitHub website, which has no such limit, and
  downloads still work when the API limit is used up.

## 1.1.2
### Fixed
- Every screen lines up: the Discord status grid and the Backup menu were one column off.
- Messages that ran past the edge of the card (mostly warnings and errors) were shortened.

### Added
- *System Info* shows the Swarlex version, so bug reports say which version they are about.

## 1.1.1
### Fixed
- After an update reopened Swarlex, closing it left the window open at a command prompt. Swarlex now closes
  such a window itself, and updates reopen it the way a double-click does. A terminal you opened yourself is
  still left open.

## 1.1.0
### Added
- **Auto-Update** (*Settings > [9]*, on by default): a new version is installed at start, before anything
  else runs, and Swarlex reopens as the new version. Turn it off to be asked first, as before.

### Fixed
- An update that was just installed is no longer announced again until the next background check.

## 1.0.0
First public release.

### Added
- **Discord & Vencord**: build and patch every Discord build, update, Plugin Hub with automatic detection of
  plugins that break the build, QuickCSS, cache cleaning, uninject.
- **Spotify & Spicetify**: apply, update, Update Guard against Spotify auto-updates, cache cleaning, restore.
- **Steam & Millennium**: verified install and update (SHA-256 plus code signature), add-on manager, cache
  cleaning, an uninstall that keeps your add-ons.
- **App Updater** for every app with a pending `winget` update.
- Full backup and restore, plus automatic safety snapshots with *Undo Last Update*.
- One-click **Repair** for what client updates tend to break.
- Self-update from GitHub releases, verified by SHA-256.
- Action history, a detailed log, *System Info* and an optional start as administrator.
