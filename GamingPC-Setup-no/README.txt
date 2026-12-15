GAMING PC SETUP  -  WINDOWS 10 / 11  (24H2, 25H2, 26H2 ready)
================================================================

FILES
  Run-Me.bat            -> double-click this (easiest)
  GamingPC-Setup.ps1    -> the setup script (auto-elevates to admin)
  Verify-GamingPC.ps1   -> checks every setting and prints PASS/FAIL

HOW TO USE ON ANY WINDOWS 10 / 11 PC
  1. Copy this whole folder to that PC (USB drive / network).
  2. Double-click  Run-Me.bat  and click Yes on the UAC prompt.
  3. Wait about 20-30 seconds. Then REBOOT once
     (needed for NumLock, icon cache and Fast Startup changes).
  4. Log file:   C:\GamingPC-Setup.log

TO CHECK THAT EVERYTHING IS APPLIED
  Right-click Verify-GamingPC.ps1 -> Run with PowerShell
  It prints PASS/FAIL for every check. Log: C:\GamingPC-Verify.log

WHAT IT CHANGES
  LAN sharing
    - network profile -> Private (all adapters)
    - firewall: Network Discovery + File and Printer Sharing + SMB rules
      (rules limited to LocalSubnet = local LAN only)
    - discovery services on Automatic
    - SMB2 on, SMB1 off
    - OPT-IN (asked at start, or -AllowOpenShare):
        * share \\<THIS-PC>\Share -> C:\Share (Everyone full access)
        * blank-password network logon allowed, guest-share client enabled
      Answer YES to the question at the start (or run with -AllowOpenShare)
      only on a trusted home/office LAN. By default the open share and
      blank-password logon stay off; existing shares still work.
  Date / time / keyboard
    - India Standard Time (UTC +5:30), 12-hour clock with AM/PM, dd-MM-yyyy
    - Windows Time service + NTP sync
    - NumLock ON at the logon screen and after login
  Power
    - High performance plan, never sleep / never hibernate / disks never off
    - screen never off, USB selective suspend off, PCIe power saving off
  Icons
    - icon cache limit 4096, Fast Startup off, icon+thumbnail cache rebuilt
    - scheduled task "GamingPC - Rebuild Icon Cache":
        * runs once per boot BEFORE Explorer loads (highest task priority)
        * boot trigger + logon trigger (second one skips, same boot)
        * clears every local user profile's icon/thumbnail cache
        * stops white desktop icons from coming back after a bad shutdown
  Unused services / Windows Search
    - telemetry (DiagTrack, dmwappushservice), MapsBroker, RetailDemo,
      lfsvc, wisvc, RemoteRegistry, Fax -> Disabled
    - SysMain -> Disabled only when every disk is an SSD (HDD-safe)
    - Print Spooler -> Disabled only when no printer is installed
    - Windows Search -> Manual (on-demand, no background indexing);
      SearchIndexer / SearchProtocolHost / SearchFilterHost start at
      Idle CPU priority via IFEO
  Windows Defender
    - game folder exclusions (all non-system drives + common launcher folders)
    - CPU limit 5% + EnableLowCpuPriority = true
    - quick scan daily 03:00
    - signature updates 1x/day at 04:30, no catch-up scans
    - no scanning of network files, Defender tasks set to low priority (9)
  Startup apps / updaters
    - Edge: startup boost OFF, background mode OFF (closes fully on exit)
    - Chrome: background mode OFF (closes fully on exit)
    - Edge / Chrome / Java updater services and scheduled tasks disabled
    - Java auto-update policy off (32-bit + 64-bit)
    - Edge/Chrome/Java auto-start Run entries removed
  Gaming
    - Game Mode on, GameDVR off
    - Nagle off, network throttling off, multimedia Games priority
    - power throttling off, telemetry off, Store auto-update off
    - Windows 11: widgets/news off, Copilot button off, Start recommendations
      off, Recall + Click to Do off
  Windows Update
    - services + scheduled tasks + policy disabled (Windows Update OFF)
    - "get latest updates as soon as available" off (Windows 11)

NOTES
  - Everything is dynamic: it uses that PC's own computer name, user name,
    drives, active network adapters and disk types. Nothing is hardcoded.
  - Windows 10 and Windows 11 (including 24H2/25H2/26H2) use the same script;
    it detects the OS and applies the extra Windows 11 tweaks automatically.
  - Defender definition updates still work (Defender has its own update channel).
  - Because this is a gaming PC, all non-system drives are excluded from
    Defender scanning. Remove the exclusion in Windows Security if a drive
    holds important personal files.
  - Only when you enable open sharing: the account has no password, so anyone
    on the LAN can open the Everyone share. Use only on a trusted LAN.
  - MsMpEng.exe (Defender engine) is a protected process, so its priority
    cannot be changed. The script uses the 5% CPU cap + low CPU priority
    setting + low-priority Defender tasks instead.

OPTIONAL SWITCHES
  powershell -ExecutionPolicy Bypass -File GamingPC-Setup.ps1 -AllowOpenShare
  powershell -ExecutionPolicy Bypass -File GamingPC-Setup.ps1 -SkipUpdateDisable
  powershell -ExecutionPolicy Bypass -File GamingPC-Setup.ps1 -SkipExplorerRestart
  powershell -ExecutionPolicy Bypass -File GamingPC-Setup.ps1 -KeepSearchIndexing

  -AllowOpenShare creates the open \\<THIS-PC>\Share (Everyone), allows
  blank-password network logon and enables the guest-share client WITHOUT
  asking. Without it the script asks once at the start and defaults to OFF.
  -KeepSearchIndexing keeps Windows Search on Automatic (background file
  indexing) while still running its processes at Idle priority.

VERIFY WITH OPEN SHARING
  Verify-GamingPC.ps1 expects the safe default (open share off). If you
  enabled open sharing, run it with the matching switch:
    powershell -ExecutionPolicy Bypass -File .\Verify-GamingPC.ps1 -AllowOpenShare

TURN WINDOWS UPDATE BACK ON LATER
  Set-Service wuauserv -StartupType Automatic
  Start-Service wuauserv
  Set-Service UsoSvc -StartupType Automatic
  Set-Service WaaSMedicSvc -StartupType Manual
  Remove-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Recurse
  Get-ScheduledTask | Where-Object { $_.TaskPath -like '*UpdateOrchestrator*' } | Enable-ScheduledTask
  (then reboot)

TURN EDGE / CHROME UPDATES BACK ON LATER
  Set-Service edgeupdate -StartupType Automatic
  Set-Service gupdate -StartupType Automatic
  Get-ScheduledTask | Where-Object { $_.TaskName -match 'EdgeUpdate|GoogleUpdate|GoogleUpdater' } | Enable-ScheduledTask

LINK TO THIS PC (only if you enabled open sharing)
  \\<THIS-PC>\Share    user: <your account>    password: (blank)
