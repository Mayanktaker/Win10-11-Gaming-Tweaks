<!-- © Mayanktaker Computers & Web Development | https://mayanktaker.com -->

# 🎮 Win10-11 Gaming Tweaks

> Turn a Windows 10 / 11 PC (Home, Pro, LTSC, up to 26H2+) into a lean gaming-only machine — one script, one click to undo.

![Platform](https://img.shields.io/badge/platform-Windows%2011%20%7C%2010%20%7C%20LTSC-0078D6?style=flat-square&logo=windows)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=flat-square&logo=powershell)
![Admin](https://img.shields.io/badge/requires-Administrator-red?style=flat-square)
![Revert](https://img.shields.io/badge/revert-included-success?style=flat-square)
![Version](https://img.shields.io/badge/version-1.12.0-blue?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-green?style=flat-square)

```bash
git clone https://github.com/Mayanktaker/Win10-11-Gaming-Tweaks.git
```

---

## 🚀 Run it

1. Copy the **whole folder** to the PC.
2. Double-click **`RUN-AS-ADMIN.cmd`** → click **Yes** on the UAC prompt.
3. **Reboot** when it finishes.

| Double-click this | To do this |
|---|---|
| `RUN-AS-ADMIN.cmd` | Run the setup |
| `CHECK-SETUP.cmd` | Audit tweaks + detect Windows Update drift (score + drift count) |
| `VIEW-LOGS.cmd` | Open the latest log in Notepad |
| `REVERT-AS-ADMIN.cmd` | Undo everything |

No typing needed. Copy-paste commands live in [`RUN-COMMANDS.txt`](RUN-COMMANDS.txt). Run the setup while signed in to the account you game on — per-user tweaks (menu, animations, Game Mode) apply to the account that approves the UAC prompt.

---

## ✨ What it does

| Area | Change |
|---|---|
| UI | Faster menus, no animations or transparency, classic menu, no startup-app delay, fast shutdown |
| Power | High/Ultimate Performance plan, never sleeps, CPU min 100%, PCIe ASPM off, monitor off after 1 hour (tunable) |
| Gaming | GameDVR off, Game Mode on, MMCSS priority, NDU leak fix, WER off, HAGS on by default (`-DisableHAGS` to skip) |
| Junk | Copilot, Widgets, Phone Link, ads, suggestions, telemetry tasks off, search UI **removed on Windows 11** (Windows 10: taskbar box hidden) unless `-KeepSearchUI`, browser/Java updaters pruned unless `-KeepBrowserUpdaters`, orphaned machine startup entries removed |
| Defender | Low CPU priority, 10% scan cap, no scheduled/catch-up scans, low-priority tasks — **real-time protection stays on**; definitions refresh during each setup run; logs engine/platform + per-process RAM. Opt-in: `-ExcludeGameFolders` (game libraries skipped), `-DefenderLowMemory` (no NIS / archive / removable / e-mail scanning — needs Tamper Protection off) |
| Apps | ~50 Store apps removed (Photos, Snipping Tool, Solitaire, Media Player kept) |
| Browser | Brave installed + updated silently (Chrome/Firefox/Zen via `-Browser`, `None` to skip) |
| Cleanup | Temp, WU cache, shader caches, NVIDIA NV cache, font cache, Recycle Bin (unless `-KeepRecycleBin`), logs — frees GBs |
| Services | ~60 slimmed, but core Windows, LAN, security, audio, GPU and Xbox services are protected; WiFi/Bluetooth/camera/scanner services only touched if the hardware is missing |
| Network | RSS on, Nagle off, NIC power-saving off, SMB1 off, Google DNS by default (`-AutoDns` probes fastest, IP never changed) |
| Time | Time zone → IST (UTC +5:30), 12-hour AM/PM clock, sync via Google NTP |
| Updates | Windows Update services, all update task folders and policies off — updates never run unless `-KeepWindowsUpdate`; the one Windows-protected update service stays on and is reported |
| Backup | Registry, services, tasks, DNS, Defender, power scheme snapshotted; old restore points purged (newest kept), fresh point created |

It never disables Defender, Firewall or SmartScreen, and never touches personal files. Windows Update is OFF by default (pass `-KeepWindowsUpdate` to keep it) — Defender definitions refresh during each setup run, and the log reminds you that Defender *platform* updates arrive through Windows Update: re-run with `-KeepWindowsUpdate` occasionally. Defender's own ~200–350 MB is the real-time engine baseline, not a leak; the run prints where its RAM goes.

---

## 🧭 Which flags should I use?

| If you… | Run with |
|---|---|
| Just want a faster gaming PC | No flags — defaults are the recommendation |
| Print from this PC | `-KeepPrintSpooler` |
| Search file contents a lot | `-KeepWindowsSearch` |
| Want maximum debloat | No flags — search UI removal, classic menu and updater pruning are defaults |
| Need the taskbar search UI | `-KeepSearchUI` |
| Want browser auto-updates | `-KeepBrowserUpdaters` |
| Prefer the Win11 right-click menu | `-KeepWin11Menu` |
| Want Chrome/Firefox/Zen instead of Brave | `-Browser Chrome` (etc.) |
| Want no extra browser at all | `-Browser None` |
| Are on a company network or outside India | `-SkipDns -SkipTimeTune` |
| Want Windows Update to keep working | `-KeepWindowsUpdate` |
| Want the fastest DNS instead of Google | `-AutoDns` |
| Want to keep Recycle Bin contents | `-KeepRecycleBin` |
| Are low on disk space | Defaults already purge old restore points before making a fresh one |
| Want to keep every old restore point | `-KeepOldRestorePoints` |
| Like transparent windows | `-KeepTransparency` |
| Want lighter Defender memory while gaming | `-ExcludeGameFolders` (game libraries skipped; blocked exclusions are printed for Windows Security) |
| Want the absolute leanest Defender (accepts less network/archive inspection) | `-DefenderLowMemory` — turn Tamper Protection off first, re-enable after |
| Want the screen to never turn off | `-MonitorOffMinutes 0` |
| Are on a laptop that should sleep | `-SleepMinutes 30` |
| Only want to check health, change nothing | `-Audit` |
| Want to see what would happen first | `-DryRun` |
| Print + need search (typical office PC; updaters are already pruned) | `-KeepPrintSpooler -KeepWindowsSearch` |

Full list with details: [`RUN-COMMANDS.txt`](RUN-COMMANDS.txt) (flags section).

---

## ↩️ Undo

Double-click **`REVERT-AS-ADMIN.cmd`**. Services, registry (including values the setup added), tasks, DNS (DHCP or static, as it was), Defender settings, power scheme, hibernation/Fast Startup, SMB1 and the search UI are restored from the first-run snapshots. Removed Store apps must be reinstalled from the Microsoft Store.

| Restored by Revert | Not restored by Revert |
|---|---|
| Service start types (first-run values) | Removed Store apps — reinstall from the Microsoft Store |
| Registry keys and values the setup created or added | Browsers installed by `-Browser` — uninstall from Settings > Apps |
| Scheduled tasks the setup disabled | `netsh` TCP global settings and the WinHTTP proxy reset |
| DNS: DHCP or static, exactly as it was configured | Time zone, clock format and time-server setting |
| Defender preferences and task priorities | Disk cleanup and Recycle Bin contents (deleted permanently) |
| Power plan, hibernation and Fast Startup | Firewall rules enabled for LAN discovery / file sharing |
| SMB1 server + client feature state | |
| Taskbar search UI (SearchHost name + owner, taskbar style) | |

---

## 🛠️ If something looks wrong

| Symptom | Fix |
|---|---|
| "Running scripts is disabled" | Use the `.cmd` launcher (it passes `-ExecutionPolicy Bypass`) |
| Nothing changes / access denied | Run as Administrator |
| Other PCs missing in Explorer → Network | Make sure the network profile is Private, re-run without `-NoLAN` |
| Search UI missing | Re-run with `-KeepSearchUI` (it auto-restores), or use Revert |
| Per-user tweaks missing (menu, animations, Game Mode) | The UAC prompt was approved with a different admin account — run it while signed in as the account you game on |
| File-content search broken | Expected — `WSearch` is off; re-run with `-KeepWindowsSearch` |
| Printing stopped | Expected — re-run with `-KeepPrintSpooler` |
| Power page in Settings is greyed out | Normal on High/Ultimate plans — use Control Panel → Power Options (`powercfg.cpl`) |
| Defender using 200–350 MB of RAM | Normal real-time engine baseline. The setup logs the split (MsMpEng, Core Service, NIS, …). Lower it with `-ExcludeGameFolders`, or `-DefenderLowMemory` with Tamper Protection off; keep the platform current (re-run with `-KeepWindowsUpdate` occasionally when updates are off) |
| `-ExcludeGameFolders` ran but exclusions are missing | Tamper Protection blocked them — add the printed folders in Windows Security → Virus & threat protection → Manage settings → Exclusions |

No FPS is promised — the script removes OS overhead; your hardware is still your hardware.

---

## 📁 Files

```
Win11-Gaming-Setup.ps1   main script        Revert.ps1            undo script
RUN-AS-ADMIN.cmd         run setup          REVERT-AS-ADMIN.cmd    undo
CHECK-SETUP.cmd          audit              VIEW-LOGS.cmd          open logs
RUN-COMMANDS.txt         copy-paste help    logs.txt               latest-run mirror
GamingPC-Setup-no/       alternate standalone variant (own README inside;
                         aggressive: disables Windows Update, opens a LAN share)
C:\ProgramData\Win11GamingSetup\   logs\ + backup\ (first-run snapshots)
```

---

## 📜 License

MIT — use it, fork it, improve it. No warranty. Read the script before running it on a production machine.
