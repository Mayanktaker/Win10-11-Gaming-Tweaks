# © Mayanktaker Computers & Web Development | https://mayanktaker.com

# Changelog

## [1.12.0]

### What's new
- Defender memory transparency: the Defender step now logs the engine/platform version, running mode, Tamper Protection state and per-process RAM (MsMpEng, MpDefenderCoreService, NisSrv, session helpers, SecurityHealthService), so where the ~200–350 MB goes is visible; `-Audit` logs the same breakdown.
- `-ExcludeGameFolders` (opt-in): adds Defender exclusions for the game-library folders that exist on the PC — Steam, Epic, Riot, Battle.net, EA, Ubisoft, GOG, XboxGames and `Games` / `SteamLibrary` on every fixed drive. Fewer scans of huge game files means less Defender memory churn while gaming. If Tamper Protection blocks exclusions, the exact folders are printed with where to add them in Windows Security; exclusions the setup added are recorded in `backup\defender-exclusions.json` and removed by Revert.
- `-DefenderLowMemory` (opt-in, advanced): turns off network exploit inspection (NIS) and UDP datagram inspection and removes archive / removable / e-mail scanning from the scan scope, keeping idle scans CPU-throttled — real-time antivirus stays on. These settings are blocked while Tamper Protection is on; the log reports what actually changed (re-enable Tamper Protection afterwards).
- Defender preference changes are now read back after applying: when Tamper Protection blocks a setting the log says "unchanged (Tamper Protection blocks it)" instead of claiming success. The first-run Defender preference backup now also covers the new settings.
- When Windows Update is off, the Defender step logs that platform/engine updates ship through Windows Update (definitions still refresh each run), so re-run with `-KeepWindowsUpdate` occasionally.
- Audit: new check that Defender real-time protection is still enabled, plus optional checks when the new flags are used (game folders excluded, network inspection disabled).

### Docs
- README flag chooser and troubleshooting rows for Defender RAM, exclusions blocked by Tamper Protection, and platform updates; RUN-COMMANDS adds the per-process RAM commands, the two new flags and the matching troubleshooting entries.

---

## [1.11.0]

### What's new
- Icon cache rebuild now really clears everything: Explorer no longer restarts mid-clean and locks the thumbnail files again; the result lists how many files were cleared and any that will refresh after reboot.
- Windows Update blocking covers every update task folder (including Update Assistant and Install Service) and now reports tasks Windows protects instead of staying silent. The one update service Windows protects is named in the log; policy + services keep updates off.
- Revert is now complete: it removes values the setup added to existing registry keys, restores DNS as DHCP when it originally came from DHCP, turns SMB1 back on only if it was on before, and restores Fast Startup exactly as it was.
- SMB1 is now disabled on both the server and the client side (the SMB1 optional feature), with its original state saved and restored by Revert.
- Power plan: cleanup now only deletes performance plans the setup itself created, so a plan you made yourself is never touched.
- Hardware-aware services: cellular, smart card and sensor services are only disabled when that hardware is missing; touch/pen detection also recognises drawing tablets.
- Per-user service instances (session copies) no longer block a system service from being disabled.
- Defender definitions refresh during re-runs too (the update service is briefly allowed for the refresh), and a dry run no longer downloads definitions.
- Audit: new checks for HAGS, classic menu, search UI, Windows Update policy, Defender scan cap, power throttling and startup delay; Modern Standby PCs no longer get a false power-plan drift.
- Browser: installers are size- and signature-checked, installs wait for the executable to appear, and on PCs without winget the vendor installer is re-run to keep the browser current (since updater services are pruned by default).
- Network: LAN discovery ignores virtual adapters, firewall rules are enabled by language-independent group IDs, and time sync reports honestly when the first resync did not succeed.
- `-SkipTimeTune` now also keeps the automatic time-zone service.
- Power detection works on non-English Windows: Modern Standby (S0) is read from the S0/S3 codes in `powercfg /a` instead of English words, and the audit's High/Ultimate plan check uses plan GUIDs (including the plan the setup created) instead of English plan names.
- `GamingPC-Setup-no` variant: the open `\\<PC>\Share` (Everyone), blank-password network logon and guest-share client are now opt-in — asked once at the start (default OFF) or enabled unattended with `-AllowOpenShare`; its verify script follows the same switch.
- README: added a "Revert restores / does not restore" table to the Undo section.

### Bug fixes
- First-run service backup is no longer overwritten on re-runs for the time and Defender services.
- Audit no longer reports a false drift on Modern Standby power plans.
- The search UI restore marker is recreated if it is missing, and the cleanup helper is removed on revert.
- Console launchers print accented/emoji text correctly; batch files get Windows line endings.
- Dry run no longer prints a stray `True` after every registry line, and reports that registry backups are skipped instead of claiming 0 keys were backed up.
- Cellular-service detection no longer mistakes "Realtek" Ethernet adapters for LTE modems, so `WwanSvc` is actually disabled on wired-only PCs.

---

## [1.10.9]

### Cleanup
- Help example no longer demos the deprecated `-EmptyRecycleBin`; docs use the new repo folder name throughout.

---

## [1.10.8]

### What's new
- Windows Update is now OFF by default (services, tasks, policies). `-KeepWindowsUpdate` keeps it fully working.
- Defender definitions are refreshed once during the run; with WU off they must be re-checked manually in Windows Security. Store apps also stop auto-updating (InstallService left alone so manual installs still work).
- WU cache reset now only runs when updates are on. `-DeepComponentCleanup` stays opt-in: with updates off it is safer (no update to conflict with) but still irreversible and slow.

---

## [1.10.7]

### What's new
- HAGS (Hardware-Accelerated GPU Scheduling) is now enabled by default; `-DisableHAGS` opts out, `-EnableHAGS` is a deprecated no-op.

### Bug fixes
- Family line now names the exact Windows release from the build number (21H2/22H2/23H2/24H2/25H2/26H2+, 2004-22H2, 1809, Server). Previously every Windows 10 was mislabeled 22H2 and every 24H2+ lumped together — e.g. build 19044 (21H2) showed as 22H2.

---

## [1.10.6]

### What's new
- Browser: Brave is installed and kept current silently by default (winget when available, else the official vendor installer). `-Browser Chrome|Firefox|Zen` picks another, `-Browser None` skips. Updates are silent; Revert does not uninstall browsers (use Settings > Apps).
- Audit scores the selected browser too.
- Why Brave: Chromium-compatible, built-in ad/tracker blocking, light on resources.

---

## [1.10.5]

### What's new
- DNS: Google Public DNS (8.8.8.8, 8.8.4.4) is now the default. New `-AutoDns` probes well-known resolvers and uses the two fastest instead.
- Recycle Bin is emptied by default. New `-KeepRecycleBin` opts out; `-EmptyRecycleBin` is now a deprecated no-op.

---

## [1.10.4]

### What's new
- Restore points: old ones are purged by default (newest kept), then a fresh point is created. Opt out with `-KeepOldRestorePoints`.
- Startup/shutdown tuning: no startup-app delay (`StartupDelayInMSec`), faster hung-app and shutdown timeouts.
- Orphaned machine startup entries (target EXE gone from a fixed drive) are removed, backed up and restored on revert. HKCU, network and removable drives are skipped.
- No registry "compactor" or "corruption scanner": those are unsafe by design. The script only removes entries it can prove are orphaned.

---

## [1.10.3]

### What's new
- Fast-by-default: browser/Java updater pruning, search-UI removal and the classic right-click menu are now defaults. New opt-outs: `-KeepBrowserUpdaters`, `-KeepSearchUI` (now a real flag), `-KeepWin11Menu`. Old `-DisableBrowserUpdaters` / `-DisableSearchUI` / `-ClassicContextMenu` still run as deprecated no-ops.
- Deliberately NOT flipped: `-EmptyRecycleBin` (deletes user files), `-DeepComponentCleanup` (irreversible ResetBase), `-EnableHAGS` (GPU-dependent), `-DisableMouseAcceleration` (changes aiming feel) stay opt-in.

---

## [1.10.2]

### What's new
- Power defaults: PC never sleeps, monitor turns off after 1 hour (was 10 minutes). Both are tunable: `-MonitorOffMinutes` (default 60, 0 = never) and `-SleepMinutes` (default 0 = never).
- Self-elevation now forwards value parameters too, so the new minute flags survive the UAC relaunch.

---

## [1.10.1]

### What's new
- Prettier console output: section headers, `✓` / `✗` audit markers, a progress bar on the audit score and cleaner banners — no behavior changed.
- Fixed garbled emoji (`â¤ï¸`) in log files: all log appends are now UTF8, and both scripts ship with a UTF-8 BOM so PowerShell 5.1 decodes them correctly.
- The DNS log line now tells the truth: it only claims "local DNS kept as fallback" when a local resolver was actually found.

---

## [1.10.0]

### What's new
- Date / time tuning: time zone set to India Standard Time (UTC +5:30), 12-hour clock with AM/PM and `dd-MM-yyyy` date format, Windows Time pointed at Google Public NTP (`time.google.com`). Opt out with `-SkipTimeTune`.
- New opt-in `-DisableBrowserUpdaters`: disables Edge / Chrome / Java updater services, scheduled tasks, auto-start entries and Java auto-update (browsers then only update when opened). Run entries and task priorities are backed up and restored by Revert.
- Defender scheduled tasks are now lowered to idle priority (with first-run backup + revert), complementing the existing 10% scan CPU cap.
- Kept-search PCs (`-KeepWindowsSearch`) now get Idle CPU/IO priority on the indexer processes via IFEO.
- Chrome background mode is now disabled by policy (closes fully on exit), same as Edge.
- Disk cleanup also clears the Windows `Caches` folder, NVIDIA `NV_Cache` and LocalService `FontCache*.dat` files.
- Transparency is now explicitly default-off on Windows 10 and 11 (up to 26H2+); add `-KeepTransparency` to keep it.
- `-Audit` now exits with the drifted-check count (0 = fully optimized), so `CHECK-SETUP.cmd` reports it and scripts can test it.

### Removed / trimmed
- Dead `SearchHost-Trim` task references removed from the setup and Revert (only `SearchHost-Kill` ever existed).
- Unused `$IsWin10` variable and the legacy `netdma` / `dca` netsh flags removed.
- Release workflow now fails if the embedded Revert script drifts from `Revert.ps1`.

---

## [1.9.0]

### What's new
- Removed all tweaks that Windows 11 build 26300 refuses (confirmed on two systems): `TaskbarDa`, GameBar PresenceWriter `ActivationType`, Dsh `AllowNewsAndInterests` (HKLM + HKCU), `Windows Feeds\EnableFeeds`, the `Microsoft.Windows.ParentalControls` app removal, and the protected services `WpnUserService_*`, `CDPUserSvc_*`, `OneSyncSvc_*`, `PimIndexMaintenanceSvc_*`, `BcastDVRUserService_*`, `BluetoothUserService_*`, `EntAppSvc` and `embeddedmode`. They are intentionally dropped on **all builds**, including older Windows 10 where some still worked: one predictable set of tweaks is better than build-specific exceptions. Their backups were removed too; Revert stays unchanged because it restores dynamically from the backup folder.
- Logs no longer contain `! unauthorized operation`, `NOCHG protected by Windows` or `could not remove` noise for these settings.

---

## [1.8.1]

### Bug fixes
- Fixed a forced taskbar search icon: v1.8.0 still wrote `SearchboxTaskbarMode=1` (icon-only mode) twice on every run. Default runs now never change the taskbar search style, and upgrading from an older version restores the original value from the first-run backups.

---

## [1.8.0]

### What's new
- **Search UI stays on by default.** The full removal (taskbar entry hidden, `SearchHost.exe` renamed, logon cleanup task) is now opt-in with `-DisableSearchUI`. Running this version also **automatically restores** a search UI that an older script version removed.
- **Right-click menu stays untouched by default.** The classic Windows 10-style menu on Windows 11 is now opt-in with `-ClassicContextMenu`.

### Notes
- `-KeepSearchUI` is now a deprecated no-op (search is kept by default); old commands using it still run fine.

---

## [1.7.1]

### What's new
- Windows 11 power settings stay usable: the script no longer leaves duplicate Ultimate Performance schemes behind (older copies are cleaned up), never activates the raw hidden template scheme, and keeps the current scheme untouched on Modern Standby (S0) systems where legacy plans break the Settings power page.
- Dry-run is now truly non-destructive: power, disk cleanup, network, DNS, SMB1, firewall, Defender, restore-point and search-UI steps are skipped instead of executed.
- Revert is now complete: registry keys the script created are deleted, missing `.reg` backups were added (Fast Startup, priority control, Nagle interfaces, CloudContent and more), Defender scan preferences are restored, hibernation is only re-enabled if it was on before, and power schemes created by the setup are removed.

### Bug fixes
- Backups are now first-run snapshots: re-runs (and `-DryRun`) no longer overwrite the original registry, power-scheme, hibernation, SMB1 and DNS backups, so Revert always restores the true pre-setup state. Delete the `backup` folder to re-baseline on purpose.
- Fixed a `Cannot find an overload for "new"` error that stopped the scheduled-task backup from ever being written.
- `NetworkThrottlingIndex` is now written as `0xffffffff` so it applies reliably, and the audit check accepts both registry readback forms.
- Firewall rules are enabled only for Private/Domain profiles; Public-profile rules stay off.
- SearchHost: if a Windows update restored the executable, the leftover `.disabled` copy is cleaned up on re-run and on revert.

---

## [1.7.0]

### What's new
- Added a non-destructive System Audit mode (`CHECK-SETUP.cmd` / `-Audit`): quickly tests your gaming settings, calculates an optimization score, and flags whether any Windows Updates have undone your tweaks without changing any files.
- Added a double-click `VIEW-LOGS.cmd` launcher to immediately find and open your latest setup logs in Notepad.
- Added pre-packaged release zip downloads to releases so you can download everything ready-to-run with a single click.

### Bug fixes
- Improved command-line parameter handling when running unattended checks alongside self-elevation.

---

## [1.6.0]

### What's new
- Added instant access `logs.txt` log saving: each run automatically writes the complete log to `logs.txt` right in your setup folder and in `C:\ProgramData\Win11GamingSetup\logs.txt` for effortless viewing.
- Added start and finish banners acknowledging Mayanktaker Computers & Web Development with website link (https://mayanktaker.com).
- Added a friendly coffee appreciation message at the conclusion of runs.

### Bug fixes
- Ensured log creation gracefully handles read-only or restricted execution folders without interruptions.

---

## [1.5.0]

### What's new
- Added full support for the latest Windows 10 consumer editions (Home and Pro 22H2) and Windows 11 updates through version 26H2.
- Automatically unlocks and activates the Ultimate Performance power profile on supported desktop systems.
- Thorough cleanup of preinstalled sponsored consumer bloatware (including Candy Crush, TikTok, Spotify, Netflix, Disney+, and social apps).
- Automatically turns off background AI monitoring, Click to Do screenshot analysis, and Windows Recall background services on newer Windows 11 releases.
- Eliminates Edge background browser tasks, automatic shopping assistants, and startup boosts that run without the browser open.
- Shuts down background device linking and cross-device sync tasks to keep CPU and memory clear for games.
- Fullscreen game optimization settings now prioritize maximum frames and lower audio/input response delay.
- Added Intel graphics shader cache to the automated cleanup routine.

### Bug fixes
- Resolved a known network data telemetry memory leak that caused gradual RAM consumption during extended multiplayer gaming sessions.
- Suppressed background error reporting and diagnostic notifications during games.

---

## [1.4.0]

### What's new
- Added preview mode (`-DryRun`) to review all planned changes before making any system modifications.
- Added option to keep push notifications (`-KeepNotifications`) so apps like Discord, Telegram, and Slack can continue displaying message popups.
- Added option to retain Windows Copilot (`-KeepCopilot`) for users who rely on the assistant.
- Added hardware-accelerated GPU scheduling option (`-EnableHAGS`) to reduce input lag on supported graphics cards.
- Expanded app cleanup to remove extra preinstalled apps including Maps, Movies & TV, People, and Sticky Notes.
- Setup summary now reports the total elapsed execution time upon completion.
- Revert now fully restores your previous power plan and re-enables any scheduled tasks that were switched off.
- Revert now creates a dedicated log file so you have a complete history of restored settings.

### Bug fixes
- Network card power management now turns off properly so adapters will not go to sleep and drop connections mid-game.
- Cleaned up private folders from temporary file cleanup to prevent accidental file deletion.
- Restoring settings no longer skips disabled background tasks.

---

## [1.3.1]

### What's new
- Windows Defender background optimization runs smoothly on clean Windows installations without enterprise management tools installed.

### Bug fixes
- Fixed an issue where the background security agent check could cause script startup errors.

---

## [1.3.0]

### What's new
- Automated DNS server testing now tests multiple resolvers and automatically assigns the two fastest ones for quicker online gaming lookups.
- Added double-click admin launchers for both setup and revert tasks without needing to type PowerShell commands.

---

## [1.2.0]

### What's new
- Completely disables background search processes by default to eliminate idle memory overhead from web view renderers.
- Reduces background antivirus processor allocation to free up resources for games.

---

## [1.1.1]

### What's new
- Automatically detects local network connections and keeps local computer discovery active so home file sharing is never interrupted.
