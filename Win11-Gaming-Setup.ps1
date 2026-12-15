# © Mayanktaker Computers & Web Development | https://mayanktaker.com
<#
.SYNOPSIS
    Windows 10 / 11 Gaming-Only PC Setup - one script for tweaks, cleanup,
    debloat and service slimming.

.DESCRIPTION
    A single, safe, reversible setup script for a gaming-only Windows machine.

    Tested and optimized for Windows 10 (Home / Pro / Enterprise 22H2, plus
    LTSC 2019/2021/2024 / IoT LTSC) and Windows 11 (21H2 through 26H2+ / build 27000+).
    Anything that does not exist on the running build (e.g. Windows 11 context menu,
    Widgets, Copilot, Recall, Click to Do, Store apps on LTSC) is safely skipped
    with a log line instead of failing.

      1.  UI / Explorer responsiveness (no animations; classic menu by default,
          -KeepWin11Menu keeps the modern menu)
      2.  Power plan + PCIe ASPM off + sleep never (gaming profile)
      3.  Gaming registry tweaks (GameDVR off, Game Mode on, MMCSS, throttling off)
      4.  Background junk off (Copilot, Widgets, Phone Link, ads, telemetry tasks)
      4b. Windows Defender resource tuning (low CPU priority, 10% scan cap)
      4c. Store app debloat (keeps Photos, Snipping Tool, Solitaire, Media Player)
    4d. Browser: Brave installed/updated silently (Chrome/Firefox/Zen via -Browser, None to skip)
      5.  Disk cleanup (temp, WER, shader caches, WinRE leftover, WU cache, icons)
      6.  Service slimming for a gaming-only PC, with LAN-aware detection:
          SSDP / UPnP / Function Discovery stay ON when the machine is on a LAN,
          so other Windows/Linux PCs remain visible in Explorer > Network
      7.  Internet / network tuning (RSS, Nagle off, QoS, NIC power saving,
          Google DNS by default (-AutoDns probes the fastest instead) - the IP address is never changed)
      8.  Icon + thumbnail cache rebuild
      9.  Automatic backup + Revert.ps1 generator

    Nothing security related is disabled: Defender, Firewall, SmartScreen
    and BITS stay untouched. Windows Update is disabled by default since
    v1.10.8 (pass -KeepWindowsUpdate to keep it). SMB2/3 and LAN discovery
    keep working; only the insecure legacy SMB1 dialect is disabled (-KeepSMB1
    keeps it for old NAS/XP boxes).

.PARAMETER Audit
    Non-destructive check of the applied gaming tweaks (no changes are made).
    Exits with the number of drifted checks (0 = fully optimised).

.PARAMETER SkipCleanup
    Skip disk cleanup and the Windows Update cache reset.

.PARAMETER SkipRestorePoint
    Do not create a System Restore point.

.PARAMETER KeepOldRestorePoints
    Keep existing restore points (by default old ones are purged, the
    newest is kept, then a fresh point is created).

.PARAMETER KeepPrintSpooler
    Keep the Print Spooler running (use this if you print from this PC).

.PARAMETER KeepWindowsSearch
    Do not touch Windows Search indexing (WSearch).

.PARAMETER DisableSysMain
    Force-disable SysMain (Superfetch). Default: auto-disable on SSD, keep on HDD.

.PARAMETER DisableMouseAcceleration
    Turn mouse acceleration off (FPS aiming). Off by default, it changes the feel.

.PARAMETER EmptyRecycleBin
    Deprecated no-op: the Recycle Bin is emptied by default since v1.10.5.
    Accepted so old commands keep working; pass -KeepRecycleBin to keep it.

.PARAMETER KeepRecycleBin
    Keep Recycle Bin contents (it is emptied by default since v1.10.5).

.PARAMETER DeepComponentCleanup
    Run DISM component store cleanup with /ResetBase (can take 10-30 minutes).

.PARAMETER SkipDebloat
    Do not remove any Store apps.

.PARAMETER KeepDefenderDailyScan
    Keep a daily Defender scan at 03:00 instead of disabling the schedule.

.PARAMETER ExcludeGameFolders
    Add Microsoft Defender exclusions for the game-library folders that exist
    on this PC (Steam, Epic, Riot, Battle.net, EA, Ubisoft, GOG, XboxGames,
    and Games/SteamLibrary folders on every fixed drive). Fewer scans of huge
    game files means less Defender memory churn while gaming. If Tamper
    Protection blocks the script, the folders to add are printed so you can
    add them in Windows Security.

.PARAMETER DefenderLowMemory
    Opt-in lean Defender footprint: turns off network exploit inspection (NIS)
    and UDP datagram inspection, and removes archive / removable / e-mail
    scanning from the scan scope, keeping idle scans CPU-throttled. Real-time
    antivirus stays on. Tamper Protection blocks these settings while it is
    on - the log reports what actually changed; re-enable it afterwards.

.PARAMETER NoLAN
    Force the LAN-discovery services off even if a LAN is detected.
    Default: they are kept running whenever the PC is on a LAN.

.PARAMETER KeepSMB1
    Do not disable SMB1. Only needed for very old NAS boxes or Windows XP
    devices that cannot speak SMB2/3. SMB1 is otherwise disabled for security.

.PARAMETER KeepWindowsUpdate
    Keep Windows Update fully working (it is disabled by default since
    v1.10.8: services, tasks and policies. Defender definitions and Store
    apps must otherwise be updated manually).

.PARAMETER DisableSearchUI
    Deprecated no-op: the search UI is removed by default since v1.10.3.
    Accepted so old commands keep working; pass -KeepSearchUI to keep it.

.PARAMETER ClassicContextMenu
    Deprecated no-op: the classic menu is the default on Windows 11 since
    v1.10.3. Accepted so old commands keep working; pass -KeepWin11Menu
    to keep the modern menu.

.PARAMETER KeepSearchUI
    Keep the taskbar search UI untouched (on Windows 11 it is removed by
    default; on Windows 10 only the taskbar box is hidden). Running with
    this flag also undoes a removal this script performed earlier.

.PARAMETER KeepCopilot
    Do not disable Windows Copilot or the standalone Copilot app.

.PARAMETER KeepNotifications
    Keep the WpnService push notification service (needed by apps like
    Discord, Telegram and Slack that use toast notifications).

.PARAMETER Browser
    Which browser to ensure is installed and current: Brave (default),
    Chrome, Firefox, Zen, or None to skip. Install/update is silent via
    winget when available, else the vendor's official installer.
    (Revert does not uninstall browsers - use Settings > Apps.)

.PARAMETER EnableHAGS
    Deprecated no-op: HAGS is enabled by default since v1.10.7.
    Accepted so old commands keep working; pass -DisableHAGS to skip it.

.PARAMETER DisableHAGS
    Keep Hardware-Accelerated GPU Scheduling off (it is enabled by default
    since v1.10.7 - lower latency on modern GPUs, ignored otherwise).

.PARAMETER DryRun
    Log what would change without making any changes. Useful for preview.

.PARAMETER DnsKeepLocalFirst
    Keep the current router/AD DNS as the first resolver and append the fastest
    public ones. Default: fastest public DNS first, existing DNS kept as fallback.

.PARAMETER SkipDns
    Do not touch DNS servers at all (IP address is never changed either way).

.PARAMETER AutoDns
    Probe well-known resolvers and use the two fastest instead of the
    default Google Public DNS (8.8.8.8, 8.8.4.4).

.PARAMETER DisableBrowserUpdaters
    Deprecated no-op: updaters are pruned by default since v1.10.3.
    Accepted so old commands keep working; pass -KeepBrowserUpdaters
    to keep Edge / Chrome / Java updater services, tasks and auto-start
    entries.

.PARAMETER KeepBrowserUpdaters
    Keep Edge / Chrome / Java updater services, scheduled tasks,
    auto-start entries and Java auto-update (they are pruned by default
    since v1.10.3 - browsers then only update when opened).

.PARAMETER KeepWin11Menu
    Keep the modern Windows 11 WinUI right-click menu (the classic menu
    is the default since v1.10.3 - faster on older CPUs).

.PARAMETER SkipTimeTune
    Do not change time zone, clock format or time-sync server.

.PARAMETER KeepTransparency
    Keep window transparency effects (they are off by default).

.PARAMETER MonitorOffMinutes
    Minutes of inactivity before the monitor turns off (default 60, 0 = never).

.PARAMETER SleepMinutes
    Minutes of inactivity before the PC sleeps (default 0 = never).

.PARAMETER NoPause
    Do not wait for a key press at the end (used for unattended runs).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\Win11-Gaming-Setup.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\Win11-Gaming-Setup.ps1 -KeepPrintSpooler -KeepWindowsUpdate

.NOTES
    Revert : .\Revert.ps1 (next to this script) or C:\ProgramData\Win11GamingSetup\Revert.ps1
    Logs   : C:\ProgramData\Win11GamingSetup\logs
    Backup : C:\ProgramData\Win11GamingSetup\backup
    Version: 1.12.0
#>

[CmdletBinding()]
param(
    [Alias('Check')]
    [switch]$Audit,
    [switch]$SkipCleanup,
    [switch]$SkipRestorePoint,
    [switch]$KeepOldRestorePoints,
    [switch]$KeepPrintSpooler,
    [switch]$KeepWindowsSearch,
    [switch]$DisableSysMain,
    [switch]$DisableMouseAcceleration,
    [switch]$EmptyRecycleBin,
    [switch]$KeepRecycleBin,
    [switch]$DeepComponentCleanup,
    [switch]$SkipDebloat,
    [switch]$KeepDefenderDailyScan,
    [switch]$ExcludeGameFolders,
    [switch]$DefenderLowMemory,
    [switch]$NoLAN,
    [switch]$KeepSMB1,
    [switch]$KeepWindowsUpdate,
    [switch]$DisableSearchUI,
    [switch]$ClassicContextMenu,
    [switch]$KeepSearchUI,
    [switch]$KeepBrowserUpdaters,
    [switch]$KeepWin11Menu,
    [switch]$KeepCopilot,
    [switch]$KeepNotifications,
    [ValidateSet('Brave','Chrome','Firefox','Zen','None')][string]$Browser = 'Brave',
    [switch]$EnableHAGS,
    [switch]$DisableHAGS,
    [switch]$DryRun,
    [switch]$SkipDns,
    [switch]$AutoDns,
    [switch]$DnsKeepLocalFirst,
    [switch]$NoPause,
    [switch]$DisableBrowserUpdaters,
    [switch]$SkipTimeTune,
    [switch]$KeepTransparency,
    [int]$MonitorOffMinutes = 60,
    [int]$SleepMinutes = 0,
    [switch]$ElevatedChild
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$ScriptVersion = '1.12.0'

# ---------------------------------------------------------------- self-elevate
if (-not $ElevatedChild) {
    $wid = [Security.Principal.WindowsIdentity]::GetCurrent()
    $isAdmin = (New-Object Security.Principal.WindowsPrincipal($wid)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) {
        $fwd = @()
        foreach ($k in $PSBoundParameters.Keys) {
            if ($k -eq 'ElevatedChild') { continue }
            $v = $PSBoundParameters[$k]
            if ($v -is [switch]) { $fwd += "-$k" }
            elseif ($null -ne $v) { $fwd += "-$k"; $fwd += "$v" }
        }
        Write-Host ''
        Write-Host ' Administrator rights are required. Please press "Yes" on the UAC prompt...' -ForegroundColor Yellow
        $argList = @('-NoProfile','-ExecutionPolicy','Bypass','-File', ('"{0}"' -f $PSCommandPath)) + $fwd + @('-ElevatedChild')
        try {
            Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList -ErrorAction Stop
        } catch {
            Write-Host ' UAC prompt was cancelled. Nothing was changed.' -ForegroundColor Red
            if (-not $NoPause) { Read-Host 'Press Enter to close' }
        }
        return
    }
}

# ---------------------------------------------------------------- environment
$Root   = 'C:\ProgramData\Win11GamingSetup'
$LogDir = Join-Path $Root 'logs'
$BakDir = Join-Path $Root 'backup'
foreach ($d in $Root, $LogDir, $BakDir) { if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null } }

# Revert.ps1 is written next to this script so script and revert stay together
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $ScriptDir -or -not (Test-Path $ScriptDir)) { $ScriptDir = $Root }

$script:LogFile = Join-Path $LogDir ('setup-{0}.log' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:LogTxtRoot = Join-Path $Root 'logs.txt'
$script:LogTxtLocal = Join-Path $ScriptDir 'logs.txt'
$svcOriginal = @{}
$script:CreatedRegPaths = [System.Collections.Generic.List[string]]::new()
$script:CreatedRegValues = [System.Collections.Generic.List[string]]::new()
$script:Changed = 0
$script:Stopwatch = [Diagnostics.Stopwatch]::StartNew()

# Initialize logs.txt with run banner
$initBanner = "════════════════════════════════════════════════════════════════════════════════`r`n" +
              ("  ◆ Win11 Gaming Setup v{0}  ·  {1}  ·  {2}`r`n" -f $ScriptVersion, (Get-Date), $env:COMPUTERNAME) +
              "  Created by Mayanktaker Computers & Web Development | https://mayanktaker.com`r`n" +
              "════════════════════════════════════════════════════════════════════════════════`r`n`r`n"
try { Set-Content -Path $script:LogTxtRoot -Value $initBanner -Encoding UTF8 -ErrorAction SilentlyContinue } catch { }
if ($ScriptDir -ne $Root -and (Test-Path $ScriptDir)) {
    try { Set-Content -Path $script:LogTxtLocal -Value $initBanner -Encoding UTF8 -ErrorAction SilentlyContinue } catch { }
}

function Log {
    param([string]$Message, [string]$Color = 'Gray')
    Write-Host $Message -ForegroundColor $Color
    $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message)
    Add-Content -Path $script:LogFile -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
    Add-Content -Path $script:LogTxtRoot -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
    if ($ScriptDir -ne $Root -and (Test-Path $ScriptDir)) {
        Add-Content -Path $script:LogTxtLocal -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
    }
}

function Section {
    param([string]$Title)
    Log ''
    Log ('  ► {0}' -f $Title) 'Cyan'
    Log ('  {0}' -f ('─' * ($Title.Length + 2))) 'DarkCyan'
}

function Set-Reg {
    param([string]$Path, [string]$Name, $Value, [string]$Type = 'DWord')
    if ($Type -eq 'DWord' -and $Value -is [int64] -and $Value -gt [int32]::MaxValue) { $Value = [int]($Value - 4294967296) }
    if ($DryRun) { Log ('  [DRY] Set-Reg {0}\{1} = {2}' -f $Path, $Name, $Value) 'DarkGray'; return }
    try {
        $regPath = ($Path -replace '^Microsoft\.PowerShell\.Core\\Registry::', '') -replace '^HKLM:\\', 'HKLM\' -replace '^HKCU:\\', 'HKCU\'
        if (-not (Test-Path $Path)) {
            # Remember keys this script creates so Revert can delete them again
            if (-not $script:CreatedRegPaths.Contains($regPath)) { $script:CreatedRegPaths.Add($regPath) }
            New-Item -Path $Path -Force -ErrorAction Stop | Out-Null
        } else {
            # Existing key: remember a brand-new value so Revert deletes it again
            if ($null -eq (Get-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue)) {
                $entry = '{0}|{1}' -f $regPath, $Name
                if (-not $script:CreatedRegValues.Contains($entry)) { $script:CreatedRegValues.Add($entry) }
            }
        }
        New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Type -Force -ErrorAction Stop | Out-Null
    } catch {
        Log ('  ! {0}\{1} -> {2}' -f $Path, $Name, $_.Exception.Message) 'DarkYellow'
    }
}

function Get-SvcStartValue {
    param([string]$Name)
    $p = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
    if (Test-Path $p) {
        $v = (Get-ItemProperty $p -ErrorAction SilentlyContinue).Start
        if ($null -ne $v) { return [int]$v }
    }
    return 3
}

# Browser catalogue: Brave is the default (light, Chromium-compatible,
# built-in ad/tracker blocking). Chrome/Firefox/Zen via -Browser.
$script:BrowserSpecs = @{
    Brave   = @{ Exe = 'brave.exe'; Display = 'Brave'; WingetId = 'Brave.Brave'; Url = 'https://referrals.brave.com/latest/BraveBrowserSetup.exe'; Args = '/silent /install';
                 Paths = @('%ProgramFiles%\BraveSoftware\Brave-Browser\Application\brave.exe','%LOCALAPPDATA%\BraveSoftware\Brave-Browser\Application\brave.exe') }
    Chrome  = @{ Exe = 'chrome.exe'; Display = 'Chrome'; WingetId = 'Google.Chrome'; Url = 'https://dl.google.com/chrome/install/latest/chrome_installer.exe'; Args = '/silent /install';
                 Paths = @('%ProgramFiles%\Google\Chrome\Application\chrome.exe','%ProgramFiles(x86)%\Google\Chrome\Application\chrome.exe') }
    Firefox = @{ Exe = 'firefox.exe'; Display = 'Firefox'; WingetId = 'Mozilla.Firefox'; Url = 'https://download.mozilla.org/?product=firefox-latest&os=win64&lang=en-US'; Args = '-ms';
                 Paths = @('%ProgramFiles%\Mozilla Firefox\firefox.exe','%ProgramFiles(x86)%\Mozilla Firefox\firefox.exe') }
    Zen     = @{ Exe = 'zen.exe'; Display = 'Zen'; WingetId = 'Zen-Team.Zen-Browser'; Url = $null; Args = '/S';
                 Paths = @('%ProgramFiles%\Zen Browser\zen.exe','%LOCALAPPDATA%\Zen Browser\zen.exe') }
}

function Find-BrowserExe {
    param([string]$Key)
    $spec = $script:BrowserSpecs[$Key]
    if (-not $spec) { return $null }
    foreach ($p in $spec.Paths) {
        try {
            $full = [System.Environment]::ExpandEnvironmentVariables($p)
            if ($full -and (Test-Path -LiteralPath $full)) { return $full }
        } catch { }
    }
    try {
        foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
            foreach ($app in @(Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue)) {
                if (([string]$app.DisplayName -match ('\b' + [regex]::Escape($spec.Display) + '\b')) -and $app.InstallLocation) {
                    $cand = Join-Path $app.InstallLocation $spec.Exe
                    if (Test-Path -LiteralPath $cand) { return $cand }
                }
            }
        }
    } catch { }
    return $null
}

# Verifies a downloaded installer: sane size, and not a tampered/broken signature
function Test-InstallerFile {
    param([string]$Path, [string]$Display, [long]$MinBytes = 50KB)
    if ((Get-Item -LiteralPath $Path -ErrorAction Stop).Length -lt $MinBytes) { throw 'download too small, aborted' }
    $sig = Get-AuthenticodeSignature -FilePath $Path -ErrorAction Stop
    if ($sig.Status -eq 'HashMismatch' -or $sig.Status -eq 'NotTrusted' -or $sig.Status -eq 'UnknownError') {
        throw ('installer signature check failed: {0}' -f $sig.Status)
    }
    if ($sig.Status -ne 'Valid') { Log ('  Note: {0} installer is not code-signed (status: {1})' -f $Display, $sig.Status) 'DarkYellow' }
}

# Waits for a freshly installed browser executable to appear
function Wait-BrowserExe {
    param([string]$Key, [int]$Seconds = 60)
    for ($i = 0; $i -lt $Seconds; $i += 2) {
        $found = Find-BrowserExe $Key
        if ($found) { return $found }
        Start-Sleep -Seconds 2
    }
    return $null
}

# Common game-library folders that exist on fixed drives (for -ExcludeGameFolders)
function Get-GameFolderCandidates {
    $list = [System.Collections.Generic.List[string]]::new()
    $sysLetter = ($env:SystemDrive -replace ':', '').ToUpper()
    $drives = @($sysLetter)
    try {
        $drives = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType = 3' -ErrorAction Stop |
            ForEach-Object { ([string]$_.DeviceID).TrimEnd(':').ToUpper() } | Where-Object { $_ -match '^[A-Z]$' })
    } catch { }
    if ($drives.Count -eq 0) { $drives = @($sysLetter) }
    $pfRoots = @(
        'Program Files\Steam\steamapps',
        'Program Files (x86)\Steam\steamapps',
        'Program Files (x86)\Epic Games',
        'Program Files\Epic Games',
        'Program Files (x86)\Riot Games',
        'Program Files\Riot Games',
        'Program Files (x86)\Battle.net',
        'Program Files\Battle.net',
        'Program Files (x86)\EA Games',
        'Program Files (x86)\Ubisoft',
        'Program Files (x86)\GOG Galaxy'
    )
    $rootDirs = @('Games', 'SteamLibrary', 'Steam', 'Epic Games', 'XboxGames', 'Battle.net')
    foreach ($d in $drives) {
        foreach ($r in $pfRoots) { $list.Add(('{0}:\{1}' -f $d, $r)) }
        foreach ($r in $rootDirs) { $list.Add(('{0}:\{1}' -f $d, $r)) }
    }
    return @($list | Where-Object { Test-Path -LiteralPath $_ -PathType Container } | Select-Object -Unique)
}

# Logs the split Defender processes (Task Manager shows them as a tree, not each process)
function Write-DefenderMemory {
    try {
        $names = @('MsMpEng', 'MpDefenderCoreService', 'MsMpEngCP', 'NisSrv', 'DefenderSessionHelper', 'SecurityHealthService')
        $parts = @(); $total = 0
        foreach ($n in $names) {
            $procs = @(Get-Process -Name $n -ErrorAction SilentlyContinue)
            if ($procs.Count -eq 0) { continue }
            $mb = [int](($procs | Measure-Object WorkingSet64 -Sum).Sum / 1MB)
            $total += $mb
            $parts += ('{0} {1} MB' -f $n, $mb)
        }
        if ($parts.Count -gt 0) { Log ('  Defender RAM: {0} MB total ({1})' -f $total, ($parts -join ', ')) 'DarkGray' }
    } catch { }
}


Log '════════════════════════════════════════════════════════════════════════════════' 'DarkCyan'
Log ('  ◆ Gaming Setup v{0}   ·   {1}   ·   {2}' -f $ScriptVersion, (Get-Date), $env:COMPUTERNAME) 'White'
Log '  Created by Mayanktaker Computers & Web Development  ·  https://mayanktaker.com' 'Cyan'
Log ('  Log: {0}' -f $script:LogFile) 'DarkGray'
Log ('  Logs: {0}' -f $script:LogTxtLocal) 'DarkGray'
Log '════════════════════════════════════════════════════════════════════════════════' 'DarkCyan'
if ($DryRun) { Log '  *** DRY-RUN MODE: no changes will be made ***' 'Yellow' }
if ($KeepSearchUI) { Log '  Search UI will be kept (-KeepSearchUI)' 'DarkGray' }
if ($DisableSearchUI) { Log '  Note: -DisableSearchUI is deprecated (removal is the default now)' 'DarkGray' }
if ($ClassicContextMenu) { Log '  Note: -ClassicContextMenu is deprecated (classic menu is the default now)' 'DarkGray' }
if ($EmptyRecycleBin) { Log '  Note: -EmptyRecycleBin is deprecated (bin is emptied by default now)' 'DarkGray' }
if ($EnableHAGS) { Log '  Note: -EnableHAGS is deprecated (HAGS is enabled by default now)' 'DarkGray' }
if ($DisableBrowserUpdaters) { Log '  Note: -DisableBrowserUpdaters is deprecated (pruning is the default now)' 'DarkGray' }

# Load an existing service backup first so a re-run never overwrites the original state
$svcBakPath = Join-Path $BakDir 'services-backup.json'
if (Test-Path $svcBakPath) {
    try {
        foreach ($r in (Get-Content $svcBakPath -Raw | ConvertFrom-Json)) {
            if ($r -and -not $svcOriginal.ContainsKey($r.Name)) { $svcOriginal[$r.Name] = [int]$r.Start }
        }
        Log ('  Existing service backup loaded: {0} entries' -f $svcOriginal.Count) 'DarkGray'
    } catch { }
}

# HKCU settings apply to the account that approved UAC: warn when that is not the desktop user
try {
    $consoleUser = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).UserName
    $elevUser = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    if ($consoleUser -and $elevUser -and ($consoleUser -ne $elevUser)) {
        Log ('  Note: elevated as {0}, but the desktop user is {1}.' -f $elevUser, $consoleUser) 'Yellow'
        Log ('        HKCU tweaks (menu, animations, Game Mode) apply to {0} only.' -f $elevUser) 'Yellow'
    }
} catch { }

# Modern Standby (S0) detection that does not depend on the Windows display
# language: powercfg /a prints the available states first, so whichever of
# S0 / S3 appears first is the sleep model the platform actually uses.
function Test-ModernStandby {
    try {
        $text = ((powercfg.exe /a) -join "`n")
        $mS0 = [regex]::Match($text, '\(\s*S0\b')
        $mS3 = [regex]::Match($text, '\(\s*S3\b')
        if ($mS0.Success -and -not $mS3.Success) { return $true }
        if ($mS3.Success -and -not $mS0.Success) { return $false }
        if ($mS0.Success -and $mS3.Success) { return ($mS0.Index -lt $mS3.Index) }
        return $false
    } catch { return $false }
}

$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem
Log ('OS : {0} (build {1})' -f $os.Caption, $os.BuildNumber) 'DarkGray'
Log ('CPU: {0}' -f (Get-CimInstance Win32_Processor | Select-Object -First 1 -ExpandProperty Name)) 'DarkGray'
Log ('RAM: {0:N1} GB' -f ($cs.TotalPhysicalMemory / 1GB)) 'DarkGray'

# Windows 11 = build 22000+. Windows 10 (incl. LTSC 2019/2021/2024), Server and
# LTSC/IoT images are supported too: anything that does not exist on the running
# build is skipped instead of failing.
$winBuild = [int]$os.BuildNumber
$IsWin11  = $winBuild -ge 22000
$IsLTSC   = ($os.Caption -match 'LTSC|EnterpriseS|IoT') -or ($os.OperatingSystemSKU -in 125,126,129)
function Get-WinVerName {
    param([int]$Build, [string]$Caption)
    if ($Caption -match 'Server') { return ('Windows Server (build {0})' -f $Build) }
    if ($Build -ge 27000) { return 'Windows 11 26H2+' }
    if ($Build -ge 26200) { return 'Windows 11 25H2' }
    if ($Build -ge 26100) { return 'Windows 11 24H2' }
    if ($Build -ge 22631) { return 'Windows 11 23H2' }
    if ($Build -ge 22621) { return 'Windows 11 22H2' }
    if ($Build -ge 22000) { return 'Windows 11 21H2' }
    if ($Build -ge 19045) { return 'Windows 10 22H2' }
    if ($Build -ge 19044) { return 'Windows 10 21H2' }
    if ($Build -ge 19043) { return 'Windows 10 21H1' }
    if ($Build -ge 19042) { return 'Windows 10 20H2' }
    if ($Build -ge 19041) { return 'Windows 10 2004' }
    if ($Build -ge 18363) { return 'Windows 10 1909' }
    if ($Build -ge 18362) { return 'Windows 10 1903' }
    if ($Build -ge 17763) { return 'Windows 10 1809' }
    if ($Build -ge 10240) { return 'Windows 10 (early build)' }
    return ('Windows (build {0})' -f $Build)
}
$verName = Get-WinVerName -Build $winBuild -Caption $os.Caption
Log ('Family: {0} ({1})' -f $verName, $(if ($IsLTSC) { 'LTSC / Enterprise' } else { 'Consumer / Standard' })) 'DarkGray'
if ($IsLTSC) { Log 'Edition: LTSC / IoT - consumer bloat is mostly missing, focusing on services and telemetry' 'DarkGray' }
else { Log 'Edition: Consumer / Standard - applying comprehensive debloat and background app pruning' 'DarkGray' }

# Non-destructive system audit mode to verify gaming optimizations and detect Windows Update drift
if ($Audit) {
    Section 'System Gaming Optimization Audit'
    Log '  Checking current system state against gaming optimization standards...' 'DarkGray'
    Log '  (Non-destructive check: zero modifications will be made)' 'DarkGray'
    Log ''

    $checksPassed = 0
    $checksTotal  = 0

    # Evaluates an audit check and records pass/drift status
    function Test-AuditCheck([string]$Name, [scriptblock]$TestBlock) {
        $script:checksTotal++
        try {
            $pass = & $TestBlock
            if ($pass) {
                $script:checksPassed++
                Log ('  ✓ {0}' -f $Name) 'Green'
            } else {
                Log ('  ✗ {0}' -f $Name) 'Yellow'
            }
        } catch {
            Log ('  ! {0} (Error: {1})' -f $Name, $_.Exception.Message) 'DarkYellow'
        }
    }

    Test-AuditCheck 'Windows Game Mode enabled' {
        (Get-ItemPropertyValue 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' -ErrorAction SilentlyContinue) -eq 1
    }

    Test-AuditCheck 'Xbox Game DVR background recording disabled' {
        $d1 = (Get-ItemPropertyValue 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' -ErrorAction SilentlyContinue) -eq 0
        $d2 = (Get-ItemPropertyValue 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' -ErrorAction SilentlyContinue) -eq 0
        $d1 -and $d2
    }

    Test-AuditCheck 'Diagnostic Tracking service (DiagTrack) disabled' {
        (Get-SvcStartValue 'DiagTrack') -eq 4
    }

    Test-AuditCheck 'WAP Push service (dmwappushservice) disabled' {
        (Get-SvcStartValue 'dmwappushservice') -eq 4
    }

    Test-AuditCheck 'Windows Telemetry data collection policy set to 0' {
        (Get-ItemPropertyValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' -ErrorAction SilentlyContinue) -eq 0
    }

    Test-AuditCheck 'Windows Consumer Cloud Content features disabled' {
        (Get-ItemPropertyValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' -ErrorAction SilentlyContinue) -eq 1
    }

    Test-AuditCheck 'Activity History & Feed tracking disabled' {
        $a1 = (Get-ItemPropertyValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'PublishUserActivities' -ErrorAction SilentlyContinue) -eq 0
        $a2 = (Get-ItemPropertyValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableActivityFeed' -ErrorAction SilentlyContinue) -eq 0
        $a1 -and $a2
    }

    Test-AuditCheck 'Multimedia network packet throttling disabled (NetworkThrottlingIndex = 0xFFFFFFFF)' {
        $nti = Get-ItemPropertyValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex' -ErrorAction SilentlyContinue
        ($nti -eq 0xffffffff) -or ($nti -eq 4294967295)
    }

    Test-AuditCheck 'Multimedia system gaming responsiveness prioritized (SystemResponsiveness = 0)' {
        (Get-ItemPropertyValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness' -ErrorAction SilentlyContinue) -eq 0
    }

    Test-AuditCheck 'Multimedia Tasks Priority set for Games (GPU Priority = 8, Priority = 6)' {
        $gp = (Get-ItemPropertyValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'GPU Priority' -ErrorAction SilentlyContinue) -eq 8
        $p  = (Get-ItemPropertyValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Priority' -ErrorAction SilentlyContinue) -eq 6
        $gp -and $p
    }

    Test-AuditCheck 'TCP latency optimization (TcpAckFrequency & TCPNoDelay) on active adapters' {
        $activeG = @(Get-CimInstance Win32_NetworkAdapterConfiguration -Filter "IPEnabled = TRUE" -ErrorAction SilentlyContinue | Select-Object -ExpandProperty SettingID)
        if ($activeG.Count -eq 0) { return $true }
        $allTuned = $true
        foreach ($g in $activeG) {
            $p = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$g"
            $ack = Get-ItemPropertyValue $p 'TcpAckFrequency' -ErrorAction SilentlyContinue
            $del = Get-ItemPropertyValue $p 'TCPNoDelay' -ErrorAction SilentlyContinue
            if ($ack -ne 1 -or $del -ne 1) { $allTuned = $false; break }
        }
        $allTuned
    }

    if (Test-ModernStandby) {
        Log '  - High/Ultimate Performance scheme check skipped (Modern Standby keeps the current plan)' 'DarkGray'
    } else {
        Test-AuditCheck 'High or Ultimate Performance power scheme active' {
            $act = ((& powercfg.exe /getactivescheme 2>&1) -join ' ')
            $actGuid = [regex]::Match($act, '[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}').Value.ToLower()
            if (-not $actGuid) { return $false }
            # GUIDs only (language-independent): the built-in plans plus the ones this setup created
            $perfGuids = @('8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c', 'e9a42b02-d5df-448d-aa00-03f14749eb61')
            $pCreated = Join-Path $BakDir 'power-created.txt'
            if (Test-Path $pCreated) {
                try { foreach ($l in (Get-Content $pCreated)) { $perfGuids += $l.Trim().ToLower() } } catch { }
            }
            $perfGuids -contains $actGuid
        }
    }

    if (-not $DisableHAGS) {
        Test-AuditCheck 'Hardware-Accelerated GPU Scheduling enabled (HwSchMode = 2)' {
            (Get-ItemPropertyValue 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' -ErrorAction SilentlyContinue) -eq 2
        }
    }

    Test-AuditCheck 'Power throttling off for games (PowerThrottlingOff = 1)' {
        (Get-ItemPropertyValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff' -ErrorAction SilentlyContinue) -eq 1
    }

    Test-AuditCheck 'Startup-app delay off (StartupDelayInMSec = 0)' {
        (Get-ItemPropertyValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' 'StartupDelayInMSec' -ErrorAction SilentlyContinue) -eq 0
    }

    if ($IsWin11 -and -not $KeepWin11Menu) {
        Test-AuditCheck 'Classic right-click menu enabled' {
            Test-Path 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'
        }
    }

    if ($IsWin11 -and -not $KeepSearchUI) {
        Test-AuditCheck 'Taskbar search UI disabled' {
            $hostExe = 'C:\Windows\SystemApps\MicrosoftWindows.Client.CBS_cw5n1h2txyewy\SearchHost.exe'
            ((Test-Path ($hostExe + '.disabled')) -or -not (Test-Path $hostExe))
        }
    }

    try {
        if (Get-Command Get-MpPreference -ErrorAction SilentlyContinue) {
            Test-AuditCheck 'Defender scan capped (low CPU priority, <= 10% CPU)' {
                $mp = Get-MpPreference
                ([bool]$mp.EnableLowCpuPriority) -and ([int]$mp.ScanAvgCPULoadFactor -le 10)
            }
        }
        if (Get-Command Get-MpComputerStatus -ErrorAction SilentlyContinue) {
            Test-AuditCheck 'Defender real-time protection enabled' {
                [bool](Get-MpComputerStatus).RealTimeProtectionEnabled
            }
        }
    } catch { }
    if ($ExcludeGameFolders) {
        try {
            if (Get-Command Get-MpPreference -ErrorAction SilentlyContinue) {
                Test-AuditCheck 'Game folders excluded from Defender scanning' {
                    $exclNow = @((Get-MpPreference).ExclusionPath)
                    $cands = @(Get-GameFolderCandidates)
                    if ($cands.Count -eq 0) { return $true }
                    @($cands | Where-Object { $exclNow -notcontains $_ }).Count -eq 0
                }
            }
        } catch { }
    }
    if ($DefenderLowMemory) {
        try {
            if (Get-Command Get-MpPreference -ErrorAction SilentlyContinue) {
                Test-AuditCheck 'Defender network inspection disabled (-DefenderLowMemory)' {
                    [bool](Get-MpPreference).DisableIntrusionPreventionSystem
                }
            }
        } catch { }
    }
    Write-DefenderMemory

    if ($IsWin11) {
        Test-AuditCheck 'Windows Copilot disabled' {
            (Get-ItemPropertyValue 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' -ErrorAction SilentlyContinue) -eq 1
        }
    }

    if ($Browser -ne 'None') {
        Test-AuditCheck ("$Browser browser installed and ready") {
            [bool](Find-BrowserExe $Browser)
        }
    }

    if (-not $KeepWindowsUpdate) {
        Test-AuditCheck 'Windows Update service disabled (wuauserv)' {
            (Get-SvcStartValue 'wuauserv') -eq 4
        }
        Test-AuditCheck 'Windows Update auto-update policy disabled (NoAutoUpdate = 1)' {
            (Get-ItemPropertyValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoUpdate' -ErrorAction SilentlyContinue) -eq 1
        }
    }

    Test-AuditCheck 'Unnecessary background services disabled (RetailDemo, MapsBroker, WMPNetworkSvc)' {
        $svcCheck = $true
        foreach ($s in @('RetailDemo', 'MapsBroker', 'WMPNetworkSvc')) {
            $start = Get-SvcStartValue $s
            if ($start -ne 4 -and (Get-Service $s -ErrorAction SilentlyContinue)) {
                $svcCheck = $false; break
            }
        }
        $svcCheck
    }

    Log ''
    Section 'Audit Summary'
    $pct = if ($checksTotal -gt 0) { [math]::Round(($checksPassed / $checksTotal) * 100) } else { 100 }
    $scoreColor = if ($pct -ge 90) { 'Green' } elseif ($pct -ge 70) { 'Yellow' } else { 'Red' }
    Log ('  Checks passed           : {0} / {1} ({2}%)' -f $checksPassed, $checksTotal, $pct) $scoreColor
    $filled = [int][math]::Floor($pct / 5)
    Log ('  [{0}{1}]' -f ('█' * $filled), ('░' * (20 - $filled))) $scoreColor
    if ($pct -eq 100) {
        Log '  Status                  : OPTIMAL - Your system is fully tuned for maximum gaming performance!' 'Green'
    } elseif ($pct -ge 80) {
        Log '  Status                  : GOOD - Minor items drifted. Run RUN-AS-ADMIN.cmd to restore 100% optimization.' 'Yellow'
    } else {
        Log '  Status                  : DRIFT DETECTED - Windows Update has reset settings. Run RUN-AS-ADMIN.cmd.' 'Red'
    }
    Log ('  Log file                : {0}' -f $script:LogFile) 'DarkGray'
    Log ('  Quick log (logs.txt)    : {0}' -f $script:LogTxtLocal) 'DarkGray'
    Log ''
    Log '════════════════════════════════════════════════════════════════════════════════' 'Cyan'
    Log '  Created with ❤️ by Mayanktaker Computers & Web Development' 'Cyan'
    Log '  Website: https://mayanktaker.com' 'Green'
    Log ''
    Log '  ☕ Did this setup save your FPS or rescue your PC from Windows bloat?' 'Yellow'
    Log '     Fuel Mayank with a coffee: https://buymeacoffee.com/mayanktaker' 'Yellow'
    Log '     (Because caffeine converts directly into higher frame rates and zero micro-stutters!)' 'DarkGray'
    Log '════════════════════════════════════════════════════════════════════════════════' 'Cyan'
    Log ''

    $drift = $checksTotal - $checksPassed
    Log ('  Exit code               : {0} (0 = fully optimized)' -f $drift) 'DarkGray'
    if (-not $NoPause) { Read-Host 'Press Enter to close' }
    exit $drift
}

$freeBefore = [math]::Round((Get-PSDrive -Name ($env:SystemDrive -replace ':','')).Free / 1GB, 2)

# ---------------------------------------------------------------- restore point
Section 'System Restore point'
if ($DryRun) {
    Log '  Skipped (dry-run: no restore point).'
} elseif (-not $SkipRestorePoint) {
    # Purge old restore points first (keep the newest), then create a fresh one
    if ($KeepOldRestorePoints) {
        Log '  Old restore points kept (-KeepOldRestorePoints).'
    } else {
        try {
            $vol = Get-CimInstance Win32_Volume -Filter ("DriveLetter = '{0}'" -f $env:SystemDrive) -ErrorAction Stop
            $shadows = @(Get-CimInstance Win32_ShadowCopy -ErrorAction Stop |
                Where-Object { $_.VolumeName -eq $vol.DeviceID } | Sort-Object InstallDate)
            if ($shadows.Count -gt 1) {
                $purged = 0
                foreach ($sh in $shadows[0..($shadows.Count - 2)]) {
                    try { Remove-CimInstance -InputObject $sh -ErrorAction Stop; $purged++ } catch { }
                }
                Log ('  Old restore points purged: {0} (newest kept)' -f $purged) 'DarkGray'
            } else {
                Log '  No old restore points to purge'
            }
        } catch {
            Log '  Restore-point purge skipped (VSS unavailable)' 'DarkYellow'
        }
    }
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description 'Before Win11 Gaming Setup' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
        Log '  Restore point created.' 'Green'
    } catch {
        Log ('  Restore point could not be created: {0}' -f $_.Exception.Message) 'DarkYellow'
    }
} else {
    Log '  Skipped (-SkipRestorePoint).'
}

# ---------------------------------------------------------------- registry backups
Section 'Registry backup'
$regBackups = @(
    @{ H = 'HKCU'; P = 'Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'; F = 'ctxmenu.reg' },
    @{ H = 'HKCU'; P = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; F = 'explorer-advanced.reg' },
    @{ H = 'HKCU'; P = 'Control Panel\Desktop'; F = 'desktop.reg' },
    @{ H = 'HKCU'; P = 'Control Panel\Mouse'; F = 'mouse.reg' },
    @{ H = 'HKCU'; P = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; F = 'personalize.reg' },
    @{ H = 'HKCU'; P = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; F = 'cdm.reg' },
    @{ H = 'HKCU'; P = 'Software\Microsoft\Windows\CurrentVersion\Search'; F = 'search.reg' },
    @{ H = 'HKCU'; P = 'Software\Policies\Microsoft\Windows\Explorer'; F = 'policy-explorer.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; F = 'policy-wsearch.reg' },
    @{ H = 'HKCU'; P = 'System\GameConfigStore'; F = 'gameconfigstore.reg' },
    @{ H = 'HKCU'; P = 'Software\Microsoft\Windows\CurrentVersion\GameDVR'; F = 'gamedvr.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; F = 'sysprofile.reg' },
    @{ H = 'HKLM'; P = 'SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; F = 'powerthrottling.reg' },
    @{ H = 'HKLM'; P = 'SYSTEM\CurrentControlSet\Services\Tcpip\Parameters'; F = 'tcpip.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; F = 'policy-windowsai.reg' },
    @{ H = 'HKCU'; P = 'Software\Policies\Microsoft\Windows\WindowsAI'; F = 'user-policy-windowsai.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; F = 'policy-copilot.reg' },
    @{ H = 'HKCU'; P = 'Software\Policies\Microsoft\Windows\WindowsCopilot'; F = 'user-policy-copilot.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; F = 'policy-do.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Edge'; F = 'policy-edge.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Google\Chrome'; F = 'policy-chrome.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\JavaSoft\Java Update\Policy'; F = 'javaupdate.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\WOW6432Node\JavaSoft\Java Update\Policy'; F = 'javaupdate-wow64.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\SearchIndexer.exe\PerfOptions'; F = 'ifeo-searchindexer.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\SearchProtocolHost.exe\PerfOptions'; F = 'ifeo-searchprotocolhost.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\SearchFilterHost.exe\PerfOptions'; F = 'ifeo-searchfilterhost.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\DataCollection'; F = 'policy-datacollection.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo'; F = 'policy-advertisinginfo.reg' },
    @{ H = 'HKCU'; P = 'Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; F = 'user-advertisinginfo.reg' },
    @{ H = 'HKLM'; P = 'SYSTEM\CurrentControlSet\Services\Ndu'; F = 'ndu.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; F = 'wer.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\System'; F = 'policy-system.reg' },
    @{ H = 'HKLM'; P = 'SYSTEM\CurrentControlSet\Control\Session Manager\Power'; F = 'session-power.reg' },
    @{ H = 'HKLM'; P = 'SYSTEM\CurrentControlSet\Control\PriorityControl'; F = 'prioritycontrol.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\GameDVR'; F = 'policy-gamedvr.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\CloudContent'; F = 'policy-cloudcontent.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\SQMClient\Windows'; F = 'policy-sqmclient.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\Psched'; F = 'policy-psched.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; F = 'policy-wuau.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; F = 'policy-windowsupdate.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching'; F = 'driversearching.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; F = 'wu-ux-settings.reg' },
    @{ H = 'HKLM'; P = 'SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces'; F = 'tcpip-interfaces.reg' },
    @{ H = 'HKCU'; P = 'Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; F = 'user-policy-explorer.reg' },
    @{ H = 'HKCU'; P = 'Control Panel\International'; F = 'international.reg' },
    @{ H = 'HKCU'; P = 'Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; F = 'user-visualeffects.reg' },
    @{ H = 'HKCU'; P = 'Software\Microsoft\GameBar'; F = 'gamebar.reg' },
    @{ H = 'HKLM'; P = 'SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; F = 'graphicsdrivers.reg' },
    @{ H = 'HKCU'; P = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; F = 'explorer-serialize.reg' },
    @{ H = 'HKCU'; P = 'Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; F = 'background-access.reg' },
    @{ H = 'HKLM'; P = 'SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config'; F = 'do-config.reg' }
)
$okBackups = 0
foreach ($b in $regBackups) {
    $psPath = if ($b.H -eq 'HKLM') { 'HKLM:\' + $b.P } else { 'HKCU:\' + $b.P }
    $bakFile = Join-Path $BakDir $b.F
    # First run wins: never overwrite an existing snapshot with current values
    if (-not $DryRun -and (Test-Path $psPath) -and -not (Test-Path $bakFile)) {
        & reg.exe export ('{0}\{1}' -f $b.H, $b.P) $bakFile /y 2>&1 | Out-Null
        if (Test-Path $bakFile) { $okBackups++ }
    } elseif (Test-Path $bakFile) {
        $okBackups++
    }
}
if ($DryRun) { Log '  [DRY] registry key backups skipped (existing snapshots are never overwritten)' 'DarkGray' }
else { Log ('  {0} registry keys backed up -> {1}' -f $okBackups, $BakDir) 'Green' }

# ================================================================ 1. UI / EXPLORER
Section 'Explorer / UI responsiveness'

# Classic right-click menu is the default on Windows 11 (fast on old CPUs);
# pass -KeepWin11Menu to keep the modern WinUI menu.
# Windows 10 already ships the classic menu, so it is never needed there.
if (-not $IsWin11) {
    Log '  Windows 10 - classic right-click menu already present, skipped' 'DarkGray'
} elseif ($KeepWin11Menu) {
    Log '  Windows 11 right-click menu kept (-KeepWin11Menu)' 'DarkGray'
} else {
    $clsid = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'
    $clsidParent = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'
    if ($DryRun) {
        Log '  [DRY] classic right-click menu: key would be created' 'DarkGray'
    } else {
        if (-not (Test-Path $clsidParent)) {
            $regKey = $clsidParent -replace '^HKCU:\\', 'HKCU\'
            if (-not $script:CreatedRegPaths.Contains($regKey)) { $script:CreatedRegPaths.Add($regKey) }
        }
        if (-not (Test-Path $clsid)) { New-Item -Path $clsid -Force | Out-Null }
        Set-ItemProperty -Path $clsid -Name '(default)' -Value '' -ErrorAction SilentlyContinue
        Log '  Classic right-click menu enabled (default; pass -KeepWin11Menu for the Win11 menu)'
    }
}

Set-Reg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' '20' 'String'
Set-Reg 'HKCU:\Control Panel\Desktop' 'MinAnimate' '0' 'String'
Set-Reg 'HKCU:\Control Panel\Desktop' 'DragFullWindows' '1' 'String'
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting' 3
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ListviewAlphaSelect' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ListviewShadow' 0
if ($KeepTransparency) {
    Log '  Transparency kept (-KeepTransparency)' 'DarkGray'
} else {
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 0
}
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowCopilotButton' 0
# Taskbar search style is never forced - SearchboxTaskbarMode stays untouched
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_IrisRecommendations' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowRecommendations' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'RecommendedContentStatus' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ExploreSuggestions' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowSyncProviderNotifications' 0
Log '  Animations / transparency / menu delay tuned'

if ($DisableMouseAcceleration) {
    Set-Reg 'HKCU:\Control Panel\Mouse' 'MouseSpeed' '0' 'String'
    Set-Reg 'HKCU:\Control Panel\Mouse' 'MouseThreshold1' '0' 'String'
    Set-Reg 'HKCU:\Control Panel\Mouse' 'MouseThreshold2' '0' 'String'
    Log '  Mouse acceleration disabled'
}

# Faster logon + shutdown: no startup-app delay, hung apps/shutdown timeouts shortened
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' 'StartupDelayInMSec' 0
Set-Reg 'HKCU:\Control Panel\Desktop' 'AutoEndTasks' '1' 'String'
Set-Reg 'HKCU:\Control Panel\Desktop' 'HungAppTimeout' '1000' 'String'
Set-Reg 'HKCU:\Control Panel\Desktop' 'WaitToKillAppTimeout' '2000' 'String'
Log '  Startup delay off, hung-app/shutdown timeouts shortened'

# ================================================================ 1b. DATE / TIME (IST)
Section 'Date / time (India Standard Time)'
if ($SkipTimeTune) {
    Log '  Skipped (-SkipTimeTune).'
} elseif ($DryRun) {
    Log '  [DRY] time zone, clock format and time server untouched' 'DarkGray'
} else {
    try {
        Set-TimeZone -Id 'India Standard Time' -ErrorAction Stop
        Log '  Time zone -> India Standard Time (UTC +5:30)' 'Green'
    } catch {
        Log ('  Time zone change skipped: {0}' -f $_.Exception.Message) 'DarkYellow'
    }
    # 12-hour clock with AM/PM, Indian date format
    $intl = 'HKCU:\Control Panel\International'
    Set-Reg $intl 'sShortTime' 'h:mm tt' 'String'
    Set-Reg $intl 'sTimeFormat' 'h:mm:ss tt' 'String'
    Set-Reg $intl 'sShortDate' 'dd-MM-yyyy' 'String'
    Set-Reg $intl 'sLongDate' 'dd MMMM yyyy' 'String'
    Log '  12-hour clock with AM/PM, dd-MM-yyyy'
    # Windows Time: automatic start + Google Public NTP (time.google.com)
    try {
        if (-not $svcOriginal.ContainsKey('w32time')) { $svcOriginal['w32time'] = [int](Get-SvcStartValue 'w32time') }
        & sc.exe config w32time start= demand 2>&1 | Out-Null
        Start-Service -Name w32time -ErrorAction SilentlyContinue
        & w32tm.exe /config /manualpeerlist:'time.google.com,0x8' /syncfromflags:manual /update 2>&1 | Out-Null
        Restart-Service -Name w32time -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 1
        & w32tm.exe /resync /force 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { Log '  Time sync -> time.google.com (Google Public NTP)' 'Green' }
        else { Log '  Time sync configured (time.google.com); the next resync runs automatically' 'DarkYellow' }
    } catch {
        Log ('  Time sync tweak skipped: {0}' -f $_.Exception.Message) 'DarkYellow'
    }
}

# ================================================================ 2. POWER
Section 'Power plan / gaming power settings'

# Back up the active power scheme GUID so Revert can restore it
$script:OrigPowerScheme = $null
try {
    $pMatch = [regex]::Match(((powercfg /getactivescheme) -join ' '), '[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}')
    if ($pMatch.Success) { $script:OrigPowerScheme = $pMatch.Value }
} catch { }
if ($script:OrigPowerScheme -and -not $DryRun -and -not (Test-Path (Join-Path $BakDir 'power-scheme.txt'))) {
    Set-Content -Path (Join-Path $BakDir 'power-scheme.txt') -Value $script:OrigPowerScheme -Encoding ASCII
    Log ('  Original power scheme backed up: {0}' -f $script:OrigPowerScheme) 'DarkGray'
}

# Remember hibernation / Fast Startup state so Revert restores exactly this
$hibState = @{ HibernationOn = $false; FastStartupOn = $false }
try {
    $hibState.HibernationOn = ((Get-ItemPropertyValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled' -ErrorAction SilentlyContinue) -eq 1)
    $hibState.FastStartupOn = ((Get-ItemPropertyValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' -ErrorAction SilentlyContinue) -eq 1)
} catch { }
if (-not $DryRun -and -not (Test-Path (Join-Path $BakDir 'hibernation-state.json'))) {
    $hibState | ConvertTo-Json | Set-Content -Path (Join-Path $BakDir 'hibernation-state.json') -Encoding UTF8
}

# Modern Standby (S0) machines keep the current scheme (forcing High/Ultimate
# there is what makes the Windows 11 power page unresponsive).
$modernStandby = Test-ModernStandby

$ultPlan = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
$hiPlan  = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
$createdSchemeFile = Join-Path $BakDir 'power-created.txt'
$createdSchemes = @()
if (Test-Path $createdSchemeFile) {
    try { $createdSchemes = @(Get-Content $createdSchemeFile | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ -match '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' }) } catch { }
}

if ($DryRun) {
    Log '  [DRY] power scheme activation and hibernation changes skipped' 'DarkGray'
} elseif ($modernStandby) {
    Log '  Modern Standby (S0) detected - keeping current scheme so Windows 11 power settings stay usable' 'Green'
    Log ('  Active plan unchanged -> {0}' -f ((powercfg /getactivescheme) -join ' ')) 'DarkGray'
} else {
    # Only GUIDs recorded in power-created.txt are reused or deleted, so a
    # user-made plan with a similar name is never touched.
    $planList = (powercfg /list) -join ' '
    $ultGuid = $null
    foreach ($g in $createdSchemes) { if ($planList -match [regex]::Escape($g)) { $ultGuid = $g; break } }
    if (-not $ultGuid) {
        foreach ($m in [regex]::Matches($planList, '([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\s*\(([^)]+)\)')) {
            if ($m.Groups[2].Value -match 'Ultimate') { $ultGuid = $m.Groups[1].Value.ToLower(); break }
        }
    }
    $schemeChanged = $false
    if (-not $ultGuid) {
        # Duplicate once and capture the NEW GUID from the output
        $dupOut = (& powercfg.exe -duplicatescheme $ultPlan 2>&1) -join ' '
        $gMatch = [regex]::Match($dupOut, '[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}')
        if ($gMatch.Success) {
            $ultGuid = $gMatch.Value.ToLower()
            if ($createdSchemes -notcontains $ultGuid) { $createdSchemes += $ultGuid; $schemeChanged = $true }
            Log ('  Ultimate Performance scheme created: {0}' -f $ultGuid) 'DarkGray'
        }
    }
    # Delete leftover copies this setup created on older runs (never other plans)
    foreach ($g in @($createdSchemes)) {
        if ($g -ne $ultGuid -and $g -ne $script:OrigPowerScheme -and ($planList -match [regex]::Escape($g))) {
            & powercfg.exe /delete $g 2>&1 | Out-Null
            $createdSchemes = @($createdSchemes | Where-Object { $_ -ne $g })
            $schemeChanged = $true
            Log ('  removed stale power scheme created by setup: {0}' -f $g) 'DarkGray'
        }
    }
    if ($schemeChanged -and $createdSchemes.Count -gt 0) {
        Set-Content -Path $createdSchemeFile -Value ($createdSchemes -join "`r`n") -Encoding ASCII
    }
    $target = $ultGuid
    if (-not $target) { $target = $hiPlan }
    & powercfg.exe /setactive $target 2>&1 | Out-Null
    $planNow = (powercfg /getactivescheme) -join ' '
    if ($planNow -notmatch [regex]::Escape($target)) {
        Log '  Could not activate performance scheme - keeping current plan' 'DarkYellow'
    } else {
        Log ('  Active plan -> {0}' -f $planNow)
        if ($IsWin11) {
            Log '  Note: Windows 11 Settings manages Power mode only on the Balanced scheme.' 'DarkGray'
            Log '  Switch plans in Control Panel > Power Options (powercfg.cpl), not Settings.' 'DarkGray'
        }
    }
}

# Processor minimum state 100% (no downclocking stutter), PCIe ASPM off, no sleep
if (-not $DryRun) {
    & powercfg.exe /setacvalueindex SCHEME_CURRENT 54533251-82be-4824-96c1-47b60b740d00 893dee8e-2bef-41e0-89c6-b55d0929964c 100 2>&1 | Out-Null
    & powercfg.exe /setacvalueindex SCHEME_CURRENT 501a4d13-42af-4429-9fd1-a8218c268e20 ee12f906-d277-404b-b6da-e5fa1a576df5 0 2>&1 | Out-Null
    if ($SleepMinutes -lt 0) { $SleepMinutes = 0 }
    if ($MonitorOffMinutes -lt 0) { $MonitorOffMinutes = 60 }
    & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_SLEEP STANDBYIDLE ($SleepMinutes * 60) 2>&1 | Out-Null
    & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_SLEEP HIBERNATEIDLE 0 2>&1 | Out-Null
    & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_VIDEO VIDEOIDLE ($MonitorOffMinutes * 60) 2>&1 | Out-Null
    $sleepTxt = if ($SleepMinutes -eq 0) { 'never' } else { ('after {0} min' -f $SleepMinutes) }
    $monTxt = if ($MonitorOffMinutes -eq 0) { 'never' } else { ('after {0} min' -f $MonitorOffMinutes) }
    Log ('  Processor min 100%, PCIe ASPM off, sleep {0}, monitor off {1}' -f $sleepTxt, $monTxt)
} else {
    Log '  [DRY] processor/ASPM/sleep index changes skipped' 'DarkGray'
}

# Fast Startup off + hibernation off (also removes hiberfil.sys)
Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 0
if ($DryRun) {
    Log '  [DRY] Fast Startup / hibernation would be turned off' 'DarkGray'
} else {
    & powercfg.exe /h off 2>&1 | Out-Null
    Log '  Fast Startup OFF, hibernation OFF'
}

# ================================================================ 3. GAMING TWEAKS
Section 'Gaming registry tweaks'

$mm = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
Set-Reg $mm 'NetworkThrottlingIndex' 0xffffffff
Set-Reg $mm 'SystemResponsiveness' 0
$games = "$mm\Tasks\Games"
Set-Reg $games 'GPU Priority' 8
Set-Reg $games 'Priority' 6
Set-Reg $games 'Scheduling Category' 'High' 'String'
Set-Reg $games 'SFIO Priority' 'High' 'String'
Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation' 38
Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff' 1

# GameDVR / Game Bar recording off, Game Mode on, FSO optimized
Set-Reg 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0
Set-Reg 'HKCU:\System\GameConfigStore' 'GameDVR_FSEBehaviorMode' 2
Set-Reg 'HKCU:\System\GameConfigStore' 'GameDVR_DXGIHonorFSEWindowsCompatible' 1
Set-Reg 'HKCU:\System\GameConfigStore' 'GameDVR_HonorUserFSEBehaviorMode' 1
Set-Reg 'HKCU:\System\GameConfigStore' 'GameDVR_EFSEFeatureFlags' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'HistoricalCaptureEnabled' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR' 0
Set-Reg 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1
Set-Reg 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 1
Set-Reg 'HKCU:\Software\Microsoft\GameBar' 'ShowStartupPanel' 0

# GameBarPresenceWriter is protected by Windows on current builds - not touched

# Network Data Usage (NDU) telemetry driver leak fix (prevents non-paged pool memory leak)
Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Services\Ndu' 'Start' 4

# Windows Error Reporting off
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting' 'Disabled' 1
Log '  MMCSS Games profile (responsiveness 0), priority 38, GameDVR off, NDU fixed, WER off'

# Hardware-Accelerated GPU Scheduling is ON by default (modern GPUs only;
# ignored on hardware that cannot use it - pass -DisableHAGS to skip it)
if ($DisableHAGS) {
    Log '  HAGS kept off (-DisableHAGS)' 'DarkGray'
} else {
    Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2
    Log '  Hardware-Accelerated GPU Scheduling enabled (default; pass -DisableHAGS to skip)'
}

# ================================================================ 4. BACKGROUND JUNK
Section 'Background apps / ads / telemetry'

# --- Copilot ---
if ($KeepCopilot) {
    Log '  Copilot kept (-KeepCopilot)' 'DarkGray'
} else {
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'RemoveMicrosoftCopilotApp' 1
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
    Set-Reg 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
    if (-not $DryRun) { Get-Process copilotapp, copilotapphost -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
    Log '  Copilot: policy off + processes stopped'
}

# --- Windows Recall / Click to Do / AI analysis (24H2 - 26H2, Copilot+ PCs) ---
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1
Set-Reg 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'AllowRecallEnablement' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableClickToDo' 1
Set-Reg 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' 'DisableClickToDo' 1
Log '  Windows Recall, Click to Do, and AI data analysis disabled (24H2-26H2)'

# --- Widgets / Phone Link / Cross Device background access ---
# Dsh / News-and-interests policy is protected by Windows - not touched
# Widgets, Phone Link and Cross Device background access are still disabled below
foreach ($pkg in 'Microsoft.WidgetsPlatformRuntime_8wekyb3d8bbwe','MicrosoftWindows.Client.WebExperience_cw5n1h2txyewy','Microsoft.YourPhone_8wekyb3d8bbwe','MicrosoftWindows.CrossDevice_cw5n1h2txyewy') {
    $k = "HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications\$pkg"
    Set-Reg $k 'Disabled' 1
    Set-Reg $k 'DisabledByUser' 1
}
if (-not $DryRun) { Get-Process WidgetService, PhoneExperienceHost, CrossDeviceExperienceHost -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
Log '  Widgets, Phone Link, and Cross Device host stopped'

# --- Ads / suggestions / consumer features ---
$cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
foreach ($n in 'SilentInstalledAppsEnabled','SystemPaneSuggestionsEnabled','SoftLandingEnabled','RotatingLockScreenOverlayEnabled',
               'OemPreInstalledAppsEnabled','PreInstalledAppsEnabled','PreInstalledAppsEverEnabled',
               'SubscribedContent-310093Enabled','SubscribedContent-338387Enabled','SubscribedContent-338388Enabled',
               'SubscribedContent-338389Enabled','SubscribedContent-353694Enabled','SubscribedContent-353696Enabled',
               'SubscribedContent-88000326Enabled','ContentDeliveryAllowed') {
    Set-Reg $cdm $n 0
}
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' 1
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableSoftLanding' 1
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableCloudOptimizedContent' 1
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows' 'CEIPEnable' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo' 'DisabledByGroupPolicy' 1
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'DoNotShowFeedbackNotifications' 1
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'AllowCrossDeviceClipboard' 0

# --- Edge background boost / sidebar / telemetry ---
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'StartupBoostEnabled' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'BackgroundModeEnabled' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'HubsSidebarEnabled' 0
# Chrome: fully close on exit instead of lingering in the background
Set-Reg 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'BackgroundModeEnabled' 0
Log '  Ads / suggestions / CEIP / Advertising ID / Edge boost off'

# --- Browser / Java updaters are pruned by default; -KeepBrowserUpdaters keeps them ---
if (-not $KeepBrowserUpdaters) {
    # Java auto-update policy (32-bit and 64-bit)
    foreach ($j in @('HKLM:\SOFTWARE\JavaSoft\Java Update\Policy','HKLM:\SOFTWARE\WOW6432Node\JavaSoft\Java Update\Policy')) {
        Set-Reg $j 'EnableJavaUpdate' 0
        Set-Reg $j 'EnableAutoUpdateCheck' 0
    }
    # Edge/Chrome/Java auto-start Run entries (backed up so Revert restores them)
    $runBakFile = Join-Path $BakDir 'run-entries-backup.json'
    $runBak = [System.Collections.Generic.List[object]]::new()
    if (Test-Path $runBakFile) {
        try { foreach ($e in @(Get-Content $runBakFile -Raw | ConvertFrom-Json)) { $runBak.Add($e) } } catch { }
    }
    $runKeys = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'
    )
    $upPattern = 'MicrosoftEdgeAutoLaunch|GoogleChromeAutoLaunch|SunJavaUpdateSched|jusched|JavaUpdate|GoogleUpdate|GoogleUpdater|EdgeAutoLaunch'
    foreach ($k in $runKeys) {
        if (-not (Test-Path -LiteralPath $k)) { continue }
        $props = Get-ItemProperty -Path $k -ErrorAction SilentlyContinue
        foreach ($p in @($props.PSObject.Properties)) {
            if ($p.Name -like 'PS*') { continue }
            if ($p.Name -match $upPattern) {
                if ($DryRun) {
                    Log ('  [DRY] remove startup entry: {0}' -f $p.Name) 'DarkGray'
                } else {
                    $kind = 'String'
                    try { $kind = [string](Get-Item -LiteralPath $k -ErrorAction Stop).GetValueKind($p.Name) } catch { }
                    $runBak.Add([PSCustomObject]@{ Key = $k; Name = $p.Name; Value = [string]$p.Value; Type = $kind })
                    Remove-ItemProperty -Path $k -Name $p.Name -Force -ErrorAction SilentlyContinue
                    Log ('  - removed startup entry: {0}' -f $p.Name) 'DarkGray'
                }
            }
        }
    }
    if (-not $DryRun -and $runBak.Count -gt 0) {
        $runBak | ConvertTo-Json | Set-Content -Path $runBakFile -Encoding UTF8
    }
    Log '  Updater services/tasks pruned in step 6 (services backed up, tasks re-enabled on revert)'
} else {
    Log '  Browser/Java updaters kept (-KeepBrowserUpdaters)' 'DarkGray'
}

# Orphaned machine startup entries: target EXE missing from a fixed drive.
# HKCU is skipped (portable/USB apps go missing when unplugged); network and
# removable drives fail closed. Everything removed is backed up for Revert.
if (-not $runBakFile) { $runBakFile = Join-Path $BakDir 'run-entries-backup.json' }
if ($null -eq $runBak) { $runBak = [System.Collections.Generic.List[object]]::new() }
if (($runBak.Count -eq 0) -and (Test-Path $runBakFile)) {
    try { foreach ($e in @(Get-Content $runBakFile -Raw | ConvertFrom-Json)) { $runBak.Add($e) } } catch { }
}
$fixedDrives = @()
try { $fixedDrives = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType = 3' -ErrorAction Stop | Select-Object -ExpandProperty DeviceID) } catch { }
if ($fixedDrives.Count -eq 0) {
    Log '  Orphaned startup scan skipped (drive list unavailable)' 'DarkYellow'
} else {
    $orphCount = 0
    foreach ($k in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run')) {
        if (-not (Test-Path -LiteralPath $k)) { continue }
        $props = Get-ItemProperty -Path $k -ErrorAction SilentlyContinue
        foreach ($p in @($props.PSObject.Properties)) {
            if ($p.Name -like 'PS*') { continue }
            $target = [string]$p.Value
            if ($target -match '^"([^"]+)"') { $target = $Matches[1] }
            else { $target = ($target -split '\s+')[0] }
            try { $target = [System.Environment]::ExpandEnvironmentVariables($target) } catch { }
            if ($target -notmatch '^[a-zA-Z]:\\') { continue }
            if ($fixedDrives -notcontains $target.Substring(0, 2).ToUpper()) { continue }
            if (Test-Path -LiteralPath $target) { continue }
            if ($DryRun) {
                Log ('  [DRY] orphaned startup entry: {0}' -f $p.Name) 'DarkGray'
                continue
            }
            $kind = 'String'
            try { $kind = [string](Get-Item -LiteralPath $k -ErrorAction Stop).GetValueKind($p.Name) } catch { }
            $runBak.Add([PSCustomObject]@{ Key = $k; Name = $p.Name; Value = [string]$p.Value; Type = $kind })
            Remove-ItemProperty -Path $k -Name $p.Name -Force -ErrorAction SilentlyContinue
            Log ('  - orphaned startup entry removed: {0}' -f $p.Name) 'DarkGray'
            $orphCount++
        }
    }
    if (-not $DryRun -and $runBak.Count -gt 0) {
        $runBak | ConvertTo-Json | Set-Content -Path $runBakFile -Encoding UTF8
    }
    Log ('  {0} orphaned machine startup entries removed (backed up, restored on revert)' -f $orphCount) 'DarkGray'
}

# --- Start menu search: local results only, no Bing / web engine ---
# The search UI is a WebView2 app on Windows 11. Web results make it load an
# extra Edge renderer process, so disabling them keeps the search box local.
$wsearchPol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'
Set-Reg $wsearchPol 'DisableWebSearch' 1
Set-Reg $wsearchPol 'ConnectedSearchUseWeb' 0
Set-Reg $wsearchPol 'AllowCortana' 0
Set-Reg $wsearchPol 'AllowSearchToUseLocation' 0
Set-Reg $wsearchPol 'AllowCloudSearch' 0
$searchCu = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'
foreach ($n in 'BingSearchEnabled','CortanaConsent','IsDeviceSearchHistoryEnabled',
               'IsDynamicSearchBoxEnabled','EnableDynamicContentInWSB') {
    Set-Reg $searchCu $n 0
}
# Taskbar search style is intentionally left alone (no forced search icon)
# No suggestion dropdown at all -> Start menu search stays fully local
Set-Reg 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1
Log '  Start menu search: Bing/web/cloud results OFF, local search only'

# --- Search UI is REMOVED by default on Windows 11; -KeepSearchUI keeps it ---
# On Windows 11 the search UI is SearchHost.exe plus an Edge WebView2 tree
# (~250 MB). The host is renamed (undoable), a logon task removes any resident
# copy, and the taskbar entry is hidden. Windows 10 keeps SearchUI.exe (only
# the taskbar box is hidden). Start menu / app launching still work. With
# -KeepSearchUI the UI stays untouched and any removal this script did is undone.
$searchMarker = Join-Path $BakDir 'searchui-disabled.json'
$killTaskName = 'SearchHost-Kill'
if ($DryRun) {
    Log '  [DRY] search UI handling skipped (pass -KeepSearchUI to keep it)' 'DarkGray'
} elseif (-not $KeepSearchUI) {
    # 1. Hide the taskbar search entry on both Windows 10 and Windows 11
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'SearchboxTaskbarMode' 0
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'SearchboxTaskbarMode' 0

    # 2. Locate SearchHost.exe (Windows 11 only; absent on most LTSC images)
    $searchExe = $null
    if ($IsWin11) {
        foreach ($k in @(
            'C:\Windows\SystemApps\MicrosoftWindows.Client.CBS_cw5n1h2txyewy\SearchHost.exe',
            'C:\Windows\SystemApps\Microsoft.Windows.Search_cw5n1h2txyewy\SearchHost.exe'
        )) { if (Test-Path $k) { $searchExe = $k; break } }
    }
    if ($IsWin11 -and -not $searchExe) {
        try {
            $cbs = Get-AppxPackage -Name 'MicrosoftWindows.Client.CBS' -ErrorAction Stop
            if ($cbs) {
                foreach ($app in ($cbs | Get-AppxPackageManifest -ErrorAction SilentlyContinue |
                        ForEach-Object { $_.Package.Applications.Application })) {
                    if ($app.Executable -eq 'SearchHost.exe') {
                        $cand = Join-Path $cbs.InstallLocation $app.Executable
                        if (Test-Path $cand) { $searchExe = $cand; break }
                    }
                }
            }
        } catch { }
    }

    # 3. Kill any resident host, then rename the executable (undoable)
    Stop-Process -Name SearchHost -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 500
    if (-not $IsWin11) {
        # Clean up a logon task an older version may have left on Windows 10
        & schtasks.exe /Delete /TN $killTaskName /F 2>&1 | Out-Null
        Remove-Item (Join-Path $Root 'kill-searchhost.ps1') -Force -ErrorAction SilentlyContinue
        Log '  Windows 10: taskbar search box hidden; SearchUI.exe left untouched' 'DarkGray'
    } elseif ($searchExe -and (Test-Path ($searchExe + '.disabled')) -and (Test-Path $searchExe)) {
        # Windows Update restored the executable: the .disabled copy is an orphan
        Remove-Item ($searchExe + '.disabled') -Force -ErrorAction SilentlyContinue
        Remove-Item $searchMarker -Force -ErrorAction SilentlyContinue
        Log '  SearchHost.exe restored by an update - cleaned up leftover copy' 'DarkGray'
    } elseif ($searchExe -and (Test-Path ($searchExe + '.disabled'))) {
        if (-not (Test-Path $searchMarker)) {
            # A previous run lost its marker: recreate it so Revert can restore
            [PSCustomObject]@{
                OriginalPath = $searchExe
                DisabledPath = $searchExe + '.disabled'
                DisabledAt   = (Get-Date -Format o)
            } | ConvertTo-Json | Set-Content -Path $searchMarker -Encoding UTF8
        }
        Log '  SearchHost.exe already disabled' 'DarkGray'
    } elseif ($searchExe -and (Test-Path $searchExe)) {
        try {
            & takeown.exe /f $searchExe 2>&1 | Out-Null
            & icacls.exe $searchExe /grant '*S-1-5-32-544:F' 2>&1 | Out-Null
            $disabledPath = $searchExe + '.disabled'
            if (Test-Path $disabledPath) { Remove-Item $disabledPath -Force -ErrorAction SilentlyContinue }
            Rename-Item -Path $searchExe -NewName 'SearchHost.exe.disabled' -Force -ErrorAction Stop
            [PSCustomObject]@{
                OriginalPath = $searchExe
                DisabledPath = $disabledPath
                DisabledAt   = (Get-Date -Format o)
            } | ConvertTo-Json | Set-Content -Path $searchMarker -Encoding UTF8
            Log ('  SearchHost.exe disabled -> {0}' -f (Split-Path $disabledPath -Leaf)) 'Green'
        } catch {
            Log ('  SearchHost rename failed: {0}' -f $_.Exception.Message) 'DarkYellow'
        }
    } else {
        Log '  SearchHost.exe not found - nothing to rename' 'DarkGray'
    }

    # 4. Logon cleanup task: belt and braces for updates that restore the file
    if ($IsWin11) {
        $killer = @'
# kill-searchhost.ps1 - keep the disabled search UI out of memory.
Stop-Process -Name SearchHost -Force -ErrorAction SilentlyContinue
'@
        $killerPath = Join-Path $Root 'kill-searchhost.ps1'
        Set-Content -Path $killerPath -Value $killer -Encoding ASCII
        & schtasks.exe /Delete /TN $killTaskName /F 2>&1 | Out-Null
        $tr = 'powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File {0}' -f $killerPath
        & schtasks.exe /Create /TN $killTaskName /TR $tr /SC ONLOGON /DELAY 0000:15 /RL HIGHEST /RU SYSTEM /F 2>&1 | Out-Null
        Log '  Search UI fully disabled; logon task SearchHost-Kill installed' 'Green'
    }
} else {
    # Default: search stays untouched. Only undo an older version's removal.
    & schtasks.exe /Delete /TN $killTaskName /F 2>&1 | Out-Null
    Remove-Item (Join-Path $Root 'kill-searchhost.ps1') -Force -ErrorAction SilentlyContinue
    if (Test-Path $searchMarker) {
        try {
            $m = Get-Content $searchMarker -Raw | ConvertFrom-Json
            $disabled = $m.DisabledPath
            $original = $m.OriginalPath
            if ((Test-Path $disabled) -and -not (Test-Path $original)) {
                & takeown.exe /f $disabled 2>&1 | Out-Null
                & icacls.exe $disabled /grant '*S-1-5-32-544:F' 2>&1 | Out-Null
                Rename-Item -Path $disabled -NewName (Split-Path $original -Leaf) -Force -ErrorAction Stop
                & icacls.exe $original /setowner 'NT SERVICE\TrustedInstaller' 2>&1 | Out-Null
                Log '  SearchHost.exe restored (name + owner)' 'Green'
            }
            Remove-Item $searchMarker -Force -ErrorAction SilentlyContinue
        } catch {
            Log ('  SearchHost restore failed: {0}' -f $_.Exception.Message) 'DarkYellow'
        }
        # Restore the original taskbar search style from the first-run backup
        # (never force icon mode - that is what produced the unwanted icon)
        foreach ($rb in @(
            @{ File = 'search.reg'; Key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' },
            @{ File = 'explorer-advanced.reg'; Key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' }
        )) {
            $rbPath = Join-Path $BakDir $rb.File
            $mode = $null
            if (Test-Path $rbPath) {
                foreach ($line in (Get-Content $rbPath)) {
                    $m = [regex]::Match($line, '^"SearchboxTaskbarMode"=dword:([0-9a-fA-F]{8})')
                    if ($m.Success) { $mode = [Convert]::ToInt32($m.Groups[1].Value, 16); break }
                }
            }
            if ($null -ne $mode) {
                Set-ItemProperty -Path $rb.Key -Name 'SearchboxTaskbarMode' -Value $mode -Type DWord -ErrorAction SilentlyContinue
            } else {
                Remove-ItemProperty -Path $rb.Key -Name 'SearchboxTaskbarMode' -ErrorAction SilentlyContinue
            }
        }
    }
    Log '  Search UI kept (-KeepSearchUI)' 'DarkGray'
}

# --- Windows 10 extras (the keys are harmless on Windows 11) ---
# Timeline / Activity history: stop the cloud upload of your activity
foreach ($n in 'EnableActivityFeed','PublishUserActivities','UploadUserActivities') {
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' $n 0
}
# Windows Feeds policy is protected by Windows - not touched
# Meet Now icon in the notification area
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'HideSCAMeetNow' 1
Log '  Windows 10 extras: timeline/activity history, Meet Now off'

# --- Scheduled tasks: telemetry and junk (Xbox tasks are kept) ---
$tasks = @(
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser',
    '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
    '\Microsoft\Windows\Application Experience\AitAgent',
    '\Microsoft\Windows\Application Experience\StartupAppTask',
    '\Microsoft\Windows\Application Experience\MareBackup',
    '\Microsoft\Windows\Application Experience\PcaWallpaperAppDetect',
    '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator',
    '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip',
    '\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask',
    '\Microsoft\Windows\Customer Experience Improvement Program\BthSQM',
    '\Microsoft\Windows\Customer Experience Improvement Program\TelTask',
    '\Microsoft\Windows\Feedback\Siuf\DmClient',
    '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload',
    '\Microsoft\Windows\Windows Error Reporting\QueueReporting',
    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
    '\Microsoft\Windows\DiskFootprint\Diagnostics',
    '\Microsoft\Windows\PI\Sqm-Tasks',
    '\Microsoft\Windows\Maintenance\WinSAT',
    '\Microsoft\Windows\Autochk\Proxy',
    '\Microsoft\Windows\Maps\MapsToastTask',
    '\Microsoft\Windows\Maps\MapsUpdateTask',
    '\Microsoft\Windows\RetailDemo\CleanupOfflineContent',
    '\Microsoft\Windows\Windows Media Sharing\UpdateLibrary',
    '\Microsoft\Windows\Device Information\Device',
    '\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem',
    '\Microsoft\Windows\CloudExperienceHost\CreateObjectTask',
    '\Microsoft\Windows\Shell\FamilySafetyMonitor',
    '\Microsoft\Windows\Shell\FamilySafetyRefresh',
    '\Microsoft\Windows\Windows AI\RecallSnapshot',
    '\Microsoft\Windows\Windows AI\SnapshotCollection'
)
$taskBakFile = Join-Path $BakDir 'tasks-backup.json'
$existingTaskBak = @()
if (Test-Path $taskBakFile) {
    try { $existingTaskBak = @(Get-Content $taskBakFile -Raw | ConvertFrom-Json) } catch { }
}
$tasksDisabledList = [System.Collections.Generic.List[string]]::new()
foreach ($bakTask in $existingTaskBak) { $tasksDisabledList.Add([string]$bakTask) }

# Disables one scheduled task; returns 'off', 'already' or 'failed'
function Disable-TaskSafe {
    param($Task)
    if ($Task.State -eq 'Disabled') { return 'already' }
    if ($DryRun) { Log ('  - [DRY] task off: {0}' -f $Task.TaskName) 'DarkGray'; return 'off' }
    try {
        Disable-ScheduledTask -TaskPath $Task.TaskPath -TaskName $Task.TaskName -ErrorAction Stop | Out-Null
        $full = $Task.TaskPath + $Task.TaskName
        if (-not $tasksDisabledList.Contains($full)) { $tasksDisabledList.Add($full) }
        Log ('  - task off: {0}' -f $Task.TaskName) 'DarkGray'
        return 'off'
    } catch {
        return 'failed'
    }
}

$taskOff = 0
$taskFail = 0
foreach ($t in $tasks) {
    try {
        $tp = (Split-Path $t -Parent).TrimEnd('\') + '\'
        $tn = Split-Path $t -Leaf
        $st = Get-ScheduledTask -TaskPath $tp -TaskName $tn -ErrorAction Stop
        $r = Disable-TaskSafe $st
        if ($r -eq 'off' -and -not $DryRun) { $taskOff++ } elseif ($r -eq 'failed') { $taskFail++ }
    } catch { }
}
if (-not $DryRun -and $tasksDisabledList.Count -gt 0) {
    $tasksDisabledList | ConvertTo-Json | Set-Content -Path $taskBakFile -Encoding UTF8
}
Log ('  {0} telemetry/junk scheduled tasks disabled' -f $taskOff)
if ($taskFail -gt 0) { Log ('  {0} task(s) could not be disabled (protected by Windows)' -f $taskFail) 'DarkYellow' }

# ================================================================ 4b. DEFENDER
Section 'Windows Defender resource tuning'
try {
    if (Get-Command Set-MpPreference -ErrorAction SilentlyContinue) {
        # Back up current Defender preferences once so Revert can restore them
        $mpBakFile = Join-Path $BakDir 'defender-preferences.json'
        if (-not $DryRun -and -not (Test-Path $mpBakFile)) {
            try {
                $pref0 = Get-MpPreference
                $mpSave = @{}
                foreach ($n in 'EnableLowCpuPriority','ScanAvgCPULoadFactor','ScanScheduleDay','ScanScheduleTime',
                               'DisableCatchupQuickScan','DisableCatchupFullScan',
                               'DisableScanningMappedNetworkDrivesForFullScan','DisableScanningNetworkFiles',
                               'DisableIntrusionPreventionSystem','DisableDatagramProcessing','DisableArchiveScanning',
                               'DisableRemovableDriveScanning','DisableEmailScanning','DisableCpuThrottleOnIdleScans',
                               'ScanOnlyIfIdleEnabled') {
                    if ($null -ne $pref0.$n) { $mpSave[$n] = $pref0.$n }
                }
                $mpSave | ConvertTo-Json | Set-Content -Path $mpBakFile -Encoding UTF8
            } catch { }
        }
        # Each setting is applied on its own: older Windows 10 builds (LTSC 2019)
        # do not know every parameter, and one unknown name must not stop the rest.
        function Set-MpSafe {
            param([string]$Name, $Value, [string]$Why)
            if ($DryRun) { Log ('  [DRY] Set-MpPreference {0} = {1}' -f $Name, $Value) 'DarkGray'; return }
            $h = @{ $Name = $Value }
            try {
                & Set-MpPreference @h -ErrorAction Stop
                # Read back: Tamper Protection can block protected settings without an error
                $nowVal = $null
                try { $nowVal = (Get-MpPreference).$Name } catch { }
                $applied = $true
                if ($null -ne $nowVal) {
                    if ($Value -is [bool]) { $applied = ([bool]$nowVal -eq [bool]$Value) }
                    elseif ($Value -is [int]) {
                        try { $applied = ([int]$nowVal -eq [int]$Value) } catch { $applied = $true }
                    }
                }
                if ($applied) { Log ('  - {0} = {1} ({2})' -f $Name, $Value, $Why) 'DarkGray' }
                else { Log ('  - {0} unchanged (Tamper Protection blocks it) - wanted {1} for: {2}' -f $Name, $Value, $Why) 'DarkYellow' }
            } catch {
                Log ('  - {0} not supported on this build, skipped' -f $Name) 'DarkGray'
            }
        }

        # Low CPU priority: MsMpEng runs in the background and yields CPU to games
        Set-MpSafe 'EnableLowCpuPriority' $true 'yield CPU to games'
        # Cap scan CPU at 10% (default 50%) - scans stay in the background
        Set-MpSafe 'ScanAvgCPULoadFactor' 10 'scan CPU cap'
        if (-not $KeepDefenderDailyScan) {
            # 8 = Never (real-time protection stays enabled)
            Set-MpSafe 'ScanScheduleDay' 8 'no scheduled scan'
        } else {
            Set-MpSafe 'ScanScheduleDay' 1 'daily scan'
            Set-MpSafe 'ScanScheduleTime' '03:00:00' 'at 03:00'
        }
        Set-MpSafe 'DisableCatchupQuickScan' $true 'no catch-up scans'
        Set-MpSafe 'DisableCatchupFullScan' $true 'no catch-up scans'
        Set-MpSafe 'DisableScanningMappedNetworkDrivesForFullScan' $true 'skip mapped drives'
        Set-MpSafe 'DisableScanningNetworkFiles' $true 'skip network files'

        if ($DefenderLowMemory) {
            # Opt-in trade-off: stop network exploit inspection (NIS) and shrink the scan scope.
            # Tamper Protection blocks these while it is on; Set-MpSafe reports what really changed.
            Set-MpSafe 'DisableIntrusionPreventionSystem' $true 'stop network exploit inspection (NIS)'
            Set-MpSafe 'DisableDatagramProcessing' $true 'stop UDP stream inspection'
            Set-MpSafe 'DisableArchiveScanning' $true 'no archive (zip/cab) scanning'
            Set-MpSafe 'DisableRemovableDriveScanning' $true 'no removable drive scans'
            Set-MpSafe 'DisableEmailScanning' $true 'no mail store scanning'
            Set-MpSafe 'DisableCpuThrottleOnIdleScans' $false 'keep CPU throttled on idle scans'
            Set-MpSafe 'ScanOnlyIfIdleEnabled' $true 'scans only when idle'
        }

        $pref = Get-MpPreference
        Log ('  Low CPU priority: {0} | Scan CPU cap: {1}% | Scheduled scan: {2}' -f $pref.EnableLowCpuPriority, $pref.ScanAvgCPULoadFactor, $pref.ScanScheduleDay) 'Green'
        Log '  Real-time protection stays ON (security intact)' 'DarkGray'

        # Where Defender's RAM goes: platform state and the split per-process working sets
        try {
            $mcs = Get-MpComputerStatus
            Log ('  Defender engine {0} | platform {1} | mode {2} | real-time {3} | tamper protection {4}' -f $mcs.AMEngineVersion, $mcs.AMProductVersion, $mcs.AMRunningMode, $mcs.RealTimeProtectionEnabled, $mcs.IsTamperProtected) 'DarkGray'
            if ($mcs.IsTamperProtected -eq $true) {
                Log '  Note: Tamper Protection is on - it blocks script changes to exclusions and scan scope (the log shows what applied).' 'DarkGray'
            }
            if (-not $KeepWindowsUpdate) {
                Log '  Platform/engine updates ship through Windows Update: with updates off, re-run with -KeepWindowsUpdate occasionally.' 'DarkGray'
            }
        } catch { }
        Write-DefenderMemory

        if ($ExcludeGameFolders) {
            $gf = @(Get-GameFolderCandidates)
            if ($gf.Count -eq 0) {
                Log '  -ExcludeGameFolders: no common game folders found on this PC - nothing excluded' 'DarkGray'
            } elseif ($DryRun) {
                Log ('  [DRY] Defender exclusions would be added for {0} game folder(s): {1}' -f $gf.Count, ($gf -join '; ')) 'DarkGray'
            } else {
                $exclNow = @((Get-MpPreference).ExclusionPath)
                $toAdd = @($gf | Where-Object { $exclNow -notcontains $_ })
                if ($toAdd.Count -eq 0) {
                    Log '  Defender exclusions: all game folders are already excluded' 'DarkGray'
                } else {
                    try { Add-MpPreference -ExclusionPath $toAdd -ErrorAction Stop }
                    catch { Log ('  Add-MpPreference failed: {0}' -f $_.Exception.Message) 'DarkYellow' }
                    $exclAfter = @((Get-MpPreference).ExclusionPath)
                    $added = @($toAdd | Where-Object { $exclAfter -contains $_ })
                    $blocked = @($toAdd | Where-Object { $exclAfter -notcontains $_ })
                    if ($added.Count -gt 0) {
                        $exBakFile = Join-Path $BakDir 'defender-exclusions.json'
                        $exBak = [System.Collections.Generic.List[string]]::new()
                        if (Test-Path $exBakFile) {
                            try { foreach ($e in @(Get-Content $exBakFile -Raw | ConvertFrom-Json)) { if ($e) { $exBak.Add([string]$e) } } } catch { }
                        }
                        foreach ($a in $added) { if (-not $exBak.Contains($a)) { $exBak.Add($a) } }
                        $exBak | ConvertTo-Json | Set-Content -Path $exBakFile -Encoding UTF8
                        Log ('  Defender exclusions added for {0} game folder(s) (restored on Revert)' -f $added.Count) 'Green'
                    }
                    if ($blocked.Count -gt 0) {
                        Log ('  Defender did not add {0} exclusion(s) (Tamper Protection or another AV is active). Add them in Windows Security -> Virus & threat protection -> Manage settings -> Exclusions:' -f $blocked.Count) 'DarkYellow'
                        foreach ($b in $blocked) { Log ('     {0}' -f $b) 'DarkYellow' }
                    }
                }
            }
        }

        # Sense = Defender for Endpoint agent. On consumer/LTSC PCs it is never
        # onboarded, but the service still burns memory with nothing to do.
        $senseOnboarded = $false
        try {
            $senseOnboarded = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows Advanced Threat Protection\Status\OnboardingCompleted') -or
                              (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows Advanced Threat Protection\Status\OnboardingInfo')
        } catch { }
        $sense = Get-CimInstance Win32_Service -Filter "Name='Sense'" -ErrorAction SilentlyContinue
        if ($sense -and $DryRun) {
            Log '  [DRY] Sense (Defender for Endpoint) would be disabled' 'DarkGray'
        } elseif ($sense -and -not $senseOnboarded) {
            if (-not $svcOriginal.ContainsKey('Sense')) { $svcOriginal['Sense'] = [int](Get-SvcStartValue 'Sense') }
            Stop-Service -Name 'Sense' -Force -ErrorAction SilentlyContinue
            & sc.exe config Sense start= disabled 2>&1 | Out-Null
            Log '  Sense (Defender for Endpoint) disabled - no MDE onboarding found' 'Green'
        } elseif ($sense) {
            Log '  KEEP Sense (this PC is onboarded to Defender for Endpoint)' 'DarkGray'
        }
    } else {
        Log '  Set-MpPreference not available (third-party antivirus?) - skipped' 'DarkYellow'
    }

    # Defender scheduled tasks -> low priority (complements the scan CPU cap)
    $defTasks = @(Get-ScheduledTask -TaskPath '\Microsoft\Windows\Windows Defender\' -ErrorAction SilentlyContinue)
    if ($defTasks.Count -gt 0) {
        $defBakFile = Join-Path $BakDir 'defender-tasks-backup.json'
        if (-not $DryRun -and -not (Test-Path $defBakFile)) {
            $defRows = @()
            foreach ($dt in $defTasks) {
                $defRows += [PSCustomObject]@{ Path = $dt.TaskPath; Name = $dt.TaskName; Priority = $dt.Settings.Priority }
            }
            $defRows | ConvertTo-Json | Set-Content -Path $defBakFile -Encoding UTF8
        }
        foreach ($dt in $defTasks) {
            if ($DryRun) {
                Log ('  [DRY] Defender task priority -> 9: {0}' -f $dt.TaskName) 'DarkGray'
                continue
            }
            try {
                $st = $dt.Settings
                $st.Priority = 9
                Set-ScheduledTask -TaskPath $dt.TaskPath -TaskName $dt.TaskName -Settings $st -ErrorAction Stop | Out-Null
                Log ('  - Defender task low priority: {0}' -f $dt.TaskName) 'DarkGray'
            } catch {
                Log ('  - Defender task priority skipped: {0}' -f $dt.TaskName) 'DarkYellow'
            }
        }
    }
    # With Windows Update off, definitions do not refresh themselves: grab a
    # fresh set now. Windows Update must be reachable for this one call, so a
    # disabled wuauserv (from an earlier run) is started temporarily.
    if (-not $KeepWindowsUpdate -and -not $DryRun) {
        $wuWasDisabled = ((Get-SvcStartValue 'wuauserv') -eq 4)
        try {
            if ($wuWasDisabled) {
                & sc.exe config wuauserv start= demand 2>&1 | Out-Null
                Start-Service -Name wuauserv -ErrorAction SilentlyContinue
                Start-Sleep -Seconds 2
            }
            Update-MpSignature -ErrorAction Stop
            Log '  Defender definitions refreshed now (Windows Update is off afterwards: they refresh on the next setup run)' 'Green'
        } catch {
            Log '  Defender definition refresh failed - definitions stay at the last downloaded set' 'DarkYellow'
        } finally {
            if ($wuWasDisabled) {
                Stop-Service -Name wuauserv -Force -ErrorAction SilentlyContinue
                & sc.exe config wuauserv start= disabled 2>&1 | Out-Null
            }
        }
    } elseif ($DryRun -and -not $KeepWindowsUpdate) {
        Log '  [DRY] Defender definition refresh skipped' 'DarkGray'
    }
} catch {
    Log ('  Defender tweak partial: {0}' -f $_.Exception.Message) 'DarkYellow'
}

# ================================================================ 4c. DEBLOAT
Section 'Store app debloat'
$appsRemoved = 0

# Camera hardware detection (used by both debloat and services)
$hasCam = $false
try {
    $hasCam = [bool](Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue |
        Where-Object { $_.PNPClass -eq 'Camera' -or $_.PNPClass -eq 'Image' } | Select-Object -First 1)
} catch { }
if ($hasCam) { Log '  Camera hardware detected - Camera app will be kept' 'DarkGray' }
else { Log '  No camera hardware - Camera app will be removed too' 'DarkGray' }

if ($SkipDebloat) {
    Log '  Skipped (-SkipDebloat).'
} else {
    # Always kept: Photos, Camera (if hardware), Media Player (ZuneMusic),
    # ScreenSketch (Snipping Tool), Microsoft Solitaire Collection, Paint, Notepad,
    # Terminal, Calculator, Store, Xbox / Gaming App, WebView, VCLibs, AppRuntime, codecs
    $RemoveApps = @(
        # Microsoft Consumer & Cloud Bloat (Windows 10 22H2 / Windows 11 21H2-26H2)
        'Clipchamp.Clipchamp',
        'Microsoft.BingNews',
        'Microsoft.BingWeather',
        'Microsoft.BingSearch',
        'Microsoft.BingFinance',
        'Microsoft.BingSports',
        'Microsoft.BingFoodAndDrink',
        'Microsoft.BingHealthAndFitness',
        'Microsoft.BingTravel',
        'Microsoft.GetHelp',
        'Microsoft.Getstarted',
        'Microsoft.MicrosoftOfficeHub',
        'Microsoft.OutlookForWindows',
        'Microsoft.PowerAutomateDesktop',
        'Microsoft.Todos',
        'MSTeams',
        'Microsoft.WindowsFeedbackHub',
        'Microsoft.WindowsAlarms',
        'Microsoft.YourPhone',
        'Microsoft.Windows.DevHome',
        'MicrosoftCorporationII.MicrosoftFamily',
        'MicrosoftCorporationII.QuickAssist',
        'Microsoft.WidgetsPlatformRuntime',
        'Microsoft.StartExperiencesApp',
        'Microsoft.Copilot',
        'Microsoft.549981C3F5F10',
        'Microsoft.WindowsMaps',
        'Microsoft.ZuneVideo',
        'Microsoft.People',
        'Microsoft.MicrosoftStickyNotes',
        'Microsoft.Microsoft3DViewer',
        'Microsoft.3DBuilder',
        'Microsoft.Print3D',
        'Microsoft.MixedReality.Portal',
        'Microsoft.SkypeApp',
        'Microsoft.Whiteboard',
        'Microsoft.OneConnect',
        'Microsoft.Messaging',
        'Microsoft.Wallet',
        'Microsoft.WindowsSoundRecorder',
        'MicrosoftWindows.CrossDevice',
        'Microsoft.Windows.Ai.Copilot.Provider',
        'Microsoft.WindowsMeetNow',

        # OEM & Sponsored Bloat (Windows 10/11 Consumer Home & Pro)
        'king.com.CandyCrushSaga',
        'king.com.CandyCrushSodaSaga',
        'king.com.BubbleWitch3Saga',
        'Facebook.Facebook',
        'Facebook.InstagramBeta',
        'BytedancePte.Ltd.TikTok',
        'SpotifyAB.SpotifyMusic',
        '4DF9E0F8.Netflix',
        'PandoraMediaInc.29680B314EFC2',
        'A926CF05.DisneyPlus',
        '5A894077.McAfeeSecurity',
        '5319275A.WhatsAppDesktop',
        'Amazon.com.Amazon',
        'AdobeSystemsIncorporated.AdobePhotoshopExpress'
    )
    if (-not $hasCam) { $RemoveApps += 'Microsoft.WindowsCamera' }

    foreach ($a in $RemoveApps) {
        $found = @(Get-AppxPackage -Name $a -AllUsers -ErrorAction SilentlyContinue)
        if ($found.Count -eq 0) { $found = @(Get-AppxPackage -Name $a -ErrorAction SilentlyContinue) }
        foreach ($pkg in $found) {
            $ok = $false
            if ($DryRun) {
                Log ('  [DRY] remove app: {0}' -f $a) 'DarkGray'
                $appsRemoved++
                continue
            }
            try { Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop; $ok = $true }
            catch {
                try { Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop; $ok = $true } catch { }
            }
            if ($ok) { Log ('  - removed {0}' -f $a) 'Green'; $appsRemoved++ }
            else { Log ('  - could not remove {0}' -f $a) 'DarkYellow' }
        }
        if (-not $DryRun) {
            try {
                Get-AppxProvisionedPackage -Online -ErrorAction Stop |
                    Where-Object { $_.DisplayName -eq $a -or $_.DisplayName -like $a } |
                    ForEach-Object { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction SilentlyContinue | Out-Null }
            } catch { }
        }
    }
    if ($appsRemoved -eq 0) {
        Log '  No removable Store apps found (normal on LTSC / IoT images)' 'DarkGray'
    } else {
        Log ('  {0} store apps removed' -f $appsRemoved) 'Cyan'
    }
}

# ================================================================ 4d. BROWSER
Section 'Web browser (Brave by default)'
if ($Browser -eq 'None') {
    Log '  Browser install skipped (-Browser None).'
} elseif ($DryRun) {
    Log ('  [DRY] would ensure {0} is installed and current (silent)' -f $Browser) 'DarkGray'
} else {
    $spec = $script:BrowserSpecs[$Browser]
    $exe = Find-BrowserExe $Browser
    if ($exe) {
        $ver = 'unknown'
        try { $ver = (Get-Item -LiteralPath $exe -ErrorAction Stop).VersionInfo.ProductVersion } catch { }
        Log ('  {0} found ({1})' -f $spec.Display, $ver) 'Green'
    }
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if ($winget -and $spec.WingetId) {
        try {
            if (-not $exe) {
                Log ('  Installing {0} via winget (silent)...' -f $spec.Display)
                & winget install -e --id $spec.WingetId --silent --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
                $exe = Wait-BrowserExe $Browser
            } else {
                Log ('  Checking {0} updates via winget (silent)...' -f $spec.Display)
                & winget upgrade -e --id $spec.WingetId --silent --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
                $exe = Find-BrowserExe $Browser
            }
            if ($exe) { Log ('  {0} ready: {1}' -f $spec.Display, $exe) 'Green' }
            else { Log ('  {0} step done but exe not found - check manually' -f $spec.Display) 'DarkYellow' }
        } catch {
            Log ('  winget step skipped: {0}' -f $_.Exception.Message) 'DarkYellow'
        }
    } elseif ($Browser -eq 'Zen') {
        # No winget (older LTSC): latest Zen installer from GitHub releases
        try {
            Log '  No winget - fetching latest Zen release from GitHub...'
            $rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/zen-browser/desktop/releases/latest' -UseBasicParsing -ErrorAction Stop
            $asset = @($rel.assets | Where-Object { $_.name -match 'zen\.installer\.exe$' } | Select-Object -First 1)
            if (-not $asset) { throw 'no installer asset in latest release' }
            $tmp = Join-Path $env:TEMP ('ZenSetup-{0}.exe' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
            Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $tmp -UseBasicParsing -ErrorAction Stop
            Test-InstallerFile -Path $tmp -Display 'Zen' -MinBytes 1MB
            Log '  Installing Zen silently...'
            Start-Process -FilePath $tmp -ArgumentList '/S' -Wait -ErrorAction Stop
            Remove-Item $tmp -Force -ErrorAction SilentlyContinue
            $exe = Wait-BrowserExe $Browser
            if ($exe) { Log ('  Zen ready: {0}' -f $exe) 'Green' }
            else { Log '  Zen installer finished but exe not found - check manually' 'DarkYellow' }
        } catch {
            Log ('  Zen install skipped: {0}' -f $_.Exception.Message) 'DarkYellow'
        }
    } elseif ($spec.Url) {
        # No winget on this build. Updater services are pruned by default, so the
        # vendor installer is re-run each time to install or keep the browser current.
        if ($exe -and $KeepBrowserUpdaters) {
            Log ('  {0} present; its own updater keeps it current (-KeepBrowserUpdaters)' -f $spec.Display) 'DarkGray'
        } else {
            try {
                $tmp = Join-Path $env:TEMP ('{0}Setup-{1}.exe' -f $Browser, (Get-Date -Format 'yyyyMMdd-HHmmss'))
                Log ('  Downloading {0} from the official vendor URL...' -f $spec.Display)
                Invoke-WebRequest -Uri $spec.Url -OutFile $tmp -UseBasicParsing -ErrorAction Stop
                Test-InstallerFile -Path $tmp -Display $spec.Display
                Log ('  Installing {0} silently...' -f $spec.Display)
                Start-Process -FilePath $tmp -ArgumentList $spec.Args -Wait -ErrorAction Stop
                Remove-Item $tmp -Force -ErrorAction SilentlyContinue
                $exe = Wait-BrowserExe $Browser
                if ($exe) { Log ('  {0} ready: {1}' -f $spec.Display, $exe) 'Green' }
                else { Log ('  {0} installer finished but exe not found - check manually' -f $spec.Display) 'DarkYellow' }
            } catch {
                Log ('  {0} install skipped: {1}' -f $spec.Display, $_.Exception.Message) 'DarkYellow'
            }
        }
    }
    Log '  Note: Revert does not uninstall browsers (use Settings > Apps)' 'DarkGray'
}

# ================================================================ 5. CLEANUP
Section 'Disk cleanup'
if ($SkipCleanup) {
    Log '  Skipped (-SkipCleanup).'
} elseif ($DryRun) {
    Log '  Skipped (dry-run: no files deleted, Windows Update cache untouched).' 'DarkGray'
} else {
    function Clear-Dir([string]$Path, [string]$Label) {
        if (-not (Test-Path $Path)) { Log ('  - {0}: not present' -f $Label) 'DarkGray'; return }
        $skip = @('Win11GamingSetup')
        $before = (Get-ChildItem $Path -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        Get-ChildItem $Path -Force -ErrorAction SilentlyContinue | Where-Object { $skip -notcontains $_.Name } | ForEach-Object {
            try { Remove-Item $_.FullName -Recurse -Force -ErrorAction Stop } catch { }
        }
        $after = (Get-ChildItem $Path -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        Log ('  - {0}: {1:N0} MB freed' -f $Label, (($before - $after) / 1MB)) 'Green'
    }

    Clear-Dir $env:TEMP 'User TEMP'
    Clear-Dir 'C:\Windows\Temp' 'Windows TEMP'
    Clear-Dir "$env:LOCALAPPDATA\CrashDumps" 'Crash dumps'
    Clear-Dir "$env:LOCALAPPDATA\Microsoft\Windows\WER" 'User WER reports'
    Clear-Dir 'C:\ProgramData\Microsoft\Windows\WER\ReportArchive' 'WER archive'
    Clear-Dir 'C:\ProgramData\Microsoft\Windows\WER\ReportQueue' 'WER queue'
    Clear-Dir 'C:\Windows\LiveKernelReports' 'Live kernel reports'
    Clear-Dir 'C:\Windows\SoftwareDistribution\Download' 'WU download cache'
    Clear-Dir "$env:LOCALAPPDATA\D3DSCache" 'DirectX shader cache'
    Clear-Dir "$env:LOCALAPPDATA\NVIDIA\DXCache" 'NVIDIA DX cache'
    Clear-Dir "$env:LOCALAPPDATA\NVIDIA\GLCache" 'NVIDIA GL cache'
    Clear-Dir "$env:LOCALAPPDATA\AMD\DxCache" 'AMD shader cache'
    Clear-Dir "$env:LOCALAPPDATA\Intel\ShaderCache" 'Intel shader cache'
    Clear-Dir "$env:LOCALAPPDATA\Microsoft\Windows\INetCache" 'INetCache'
    Clear-Dir "$env:LOCALAPPDATA\Microsoft\Windows\Caches" 'Windows caches'
    Clear-Dir 'C:\ProgramData\NVIDIA Corporation\NV_Cache' 'NVIDIA NV cache'
    # Font cache data files (rebuilt automatically on next boot)
    try {
        Get-ChildItem 'C:\Windows\ServiceProfiles\LocalService\AppData\Local' -Filter 'FontCache*.dat' -Force -ErrorAction Stop |
            ForEach-Object { try { Remove-Item $_.FullName -Force -ErrorAction Stop; Log ('  - FontCache: removed {0}' -f $_.Name) 'DarkGray' } catch { } }
    } catch { }
    Clear-Dir 'C:\ProgramData\Microsoft\Windows\WER\Temp' 'WER temp'

    # Delivery Optimization cache
    try { Delete-DeliveryOptimizationCache -Force -ErrorAction Stop; Log '  - Delivery Optimization cache cleared' 'Green' }
    catch { Clear-Dir 'C:\Windows\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache' 'DO cache' }

    # WinRE leftover after feature updates (often several GB)
    if (Test-Path 'C:\$WinREAgent') {
        & takeown.exe /f 'C:\$WinREAgent' /r /d y 2>&1 | Out-Null
        & icacls.exe 'C:\$WinREAgent' /grant '*S-1-5-32-544:F' /t /c 2>&1 | Out-Null
        Remove-Item 'C:\$WinREAgent' -Recurse -Force -ErrorAction SilentlyContinue
        if (-not (Test-Path 'C:\$WinREAgent')) { Log '  - $WinREAgent removed' 'Green' } else { Log '  - $WinREAgent partially left' 'DarkYellow' }
    }

    # Windows logs older than 7 days
    $logBytes = 0
    Get-ChildItem 'C:\Windows\Logs' -Recurse -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } |
        ForEach-Object { try { $logBytes += $_.Length; Remove-Item $_.FullName -Force -ErrorAction Stop } catch { } }
    Log ('  - Windows logs: {0:N0} MB freed' -f ($logBytes / 1MB)) 'Green'

    if (-not $KeepRecycleBin) {
        try { Clear-RecycleBin -Force -ErrorAction Stop; Log '  - Recycle Bin emptied (default; pass -KeepRecycleBin to keep it)' 'Green' } catch { }
    }

    if ($DeepComponentCleanup) {
        Log '  - DISM component cleanup running (this can take a while)...'
        & Dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase 2>&1 | Out-Null
        Log '  - DISM component cleanup done' 'Green'
    }

    # --- Windows Update cache reset (only useful when updates are on) ---
    if (-not $KeepWindowsUpdate) {
        Log '  - Windows Update cache reset skipped (updates are disabled)' 'DarkGray'
    } else {
        Log '  - Resetting Windows Update cache...'
        foreach ($s in 'wuauserv','bits','cryptSvc','msiserver','UsoSvc','WaaSMedicSvc') {
            Stop-Service -Name $s -Force -ErrorAction SilentlyContinue
        }
        $ts = Get-Date -Format 'yyyyMMdd-HHmmss'
        if (Test-Path 'C:\Windows\SoftwareDistribution') { Rename-Item 'C:\Windows\SoftwareDistribution' "SoftwareDistribution.old-$ts" -Force -ErrorAction SilentlyContinue }
        if (Test-Path 'C:\Windows\System32\catroot2') { Rename-Item 'C:\Windows\System32\catroot2' "catroot2.old-$ts" -Force -ErrorAction SilentlyContinue }
        foreach ($s in 'wuauserv','bits','cryptSvc','msiserver','UsoSvc','WaaSMedicSvc') { Start-Service -Name $s -ErrorAction SilentlyContinue }
        Get-ChildItem 'C:\Windows' -Filter 'SoftwareDistribution.old-*' -Directory -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        Get-ChildItem 'C:\Windows\System32' -Filter 'catroot2.old-*' -Directory -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        Log '  - Windows Update cache reset done' 'Green'
    }
}

$freeMid = [math]::Round((Get-PSDrive -Name ($env:SystemDrive -replace ':','')).Free / 1GB, 2)
Log ('  Free space: {0} GB -> {1} GB' -f $freeBefore, $freeMid) 'White'

# ================================================================ 6. SERVICES
Section 'Service slimming (gaming-only PC)'

# Never touched: core Windows, LAN/SMB, security, audio, GPU, Xbox gaming
$Protected = @(
    'RpcSs','DcomLaunch','RpcEptMapper','LSM','SamSs','Winmgmt','EventLog','Schedule','ProfSvc','gpsvc',
    'UserManager','BrokerInfrastructure','SystemEventsBroker','Power','PlugPlay','nsi','Dhcp','Dnscache',
    'NlaSvc','netprofm','Nlm','Ndu','LanmanWorkstation','LanmanServer','lmhosts','iphlpsvc','mpssvc',
    'WinDefend','SecurityHealthService','wscsvc','SgrmBroker','CryptSvc','BITS',
    'TrustedInstaller','msiserver','Audiosrv','AudioEndpointBuilder',
    'Wcmsvc','Themes','TextInputManagementService','CoreMessagingRegistrar','StateRepository','TokenBroker',
    'KeyIso','VaultSvc','AppXSvc','ClipSVC','InstallService','LicenseManager','wlidsvc','XblAuthManager',
    'XblGameSave','XboxGipSvc','XboxNetApiSvc','GamingServices','GamingServicesNet','GameInputSvc',
    'FDResPub','fdPHost','dot3svc','EapHost','PolicyAgent','NcaSvc','NcbService','camsvc',
    'TimeBrokerSvc','QWAVE','SharedAccess','DeviceInstall','DsmSvc',
    'TermService','UmRdpService','SessionEnv','NVDisplay.ContainerLocalSystem','Appinfo'
)

function Resolve-SvcName {
    param([string]$Pattern)
    if ($Pattern -match '[\*\?]') {
        return @(Get-Service -Name $Pattern -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
    }
    return @($Pattern)
}

function Set-SvcStart {
    param([string]$Pattern, [string]$StartValue, [string]$Why)
    $wantReg = switch ($StartValue) { 'auto' {2} 'demand' {3} 'disabled' {4} default {3} }
    foreach ($n in (Resolve-SvcName $Pattern)) {
        if ($Protected -contains $n) { Log ('  KEEP  {0,-42} {1}' -f $n, '(protected)') 'DarkGray'; continue }
        $w = Get-CimInstance Win32_Service -Filter ("Name='{0}'" -f $n) -ErrorAction SilentlyContinue
        if (-not $w) { continue }
        if (-not $svcOriginal.ContainsKey($n)) { $svcOriginal[$n] = [int](Get-SvcStartValue $n) }
        if ($DryRun) {
            Log ('  [DRY] SET  {0,-42} {1,-9} -> {2,-9} {3}' -f $n, $w.StartMode, $StartValue, $Why) 'DarkGray'
            $script:Changed++
            continue
        }
        $curReg = [int](Get-SvcStartValue $n)
        if ($curReg -eq $wantReg -and ($StartValue -ne 'disabled' -or $w.State -ne 'Running')) { continue }
        if ($StartValue -eq 'disabled') {
            # Per-user service instances (Name_hexid) are session-scoped, not a real dependency
            $runningDeps = @((Get-Service -Name $n -ErrorAction SilentlyContinue).DependentServices |
                Where-Object { $_.Status -eq 'Running' -and $Protected -notcontains $_.Name -and $_.Name -notmatch '_[0-9a-f]{6,}$' })
            if ($runningDeps.Count -gt 0) {
                Log ('  SKIP  {0,-42} dependents running: {1}' -f $n, (($runningDeps | Select-Object -ExpandProperty Name) -join ',')) 'DarkYellow'
                continue
            }
            if ($w.State -eq 'Running') {
                Stop-Service -Name $n -Force -ErrorAction SilentlyContinue
                Start-Sleep -Milliseconds 150
            }
        }
        & sc.exe config $n start= $StartValue 2>&1 | Out-Null
        $after = (Get-CimInstance Win32_Service -Filter ("Name='{0}'" -f $n) -ErrorAction SilentlyContinue).StartMode
        $afterReg = [int](Get-SvcStartValue $n)
        if ($afterReg -ne $wantReg) {
            Log ('  NOCHG {0,-42} {1,-9} (protected - Windows keeps it)' -f $n, $w.StartMode) 'DarkYellow'
            continue
        }
        Log ('  {0,-6} {1,-42} {2,-9} -> {3,-9} {4}' -f 'SET', $n, $w.StartMode, $after, $Why) 'Green'
        $script:Changed++
    }
}

# ============================================================ LAN DISCOVERY
# Explorer > Network and \\hostname / \\IP browsing depend on these services.
# Disabling SSDPSRV / upnphost used to make every other LAN PC disappear while
# direct file transfer still worked. Decide from the machine's own state.
Log '-- LAN discovery (auto-detected) --'
$lanPresent = $false
$lanReasons = @()

if ($NoLAN) {
    Log '  LAN detection overridden (-NoLAN) - discovery services will be slimmed' 'DarkYellow'
} else {
    # 1. An active Private or Domain network profile means a trusted LAN
    try {
        foreach ($pf in @(Get-NetConnectionProfile -ErrorAction Stop)) {
            if ([string]$pf.NetworkCategory -in @('Private','Domain','DomainAuthenticated')) {
                $lanPresent = $true
                $lanReasons += ('{0}={1}' -f $pf.InterfaceAlias, $pf.NetworkCategory)
            }
        }
    } catch { }

    # 2. RFC1918 address on a physical adapter also counts (virtual adapters ignored)
    try {
        $physIf = @(Get-NetAdapter -Physical -ErrorAction Stop | Select-Object -ExpandProperty ifIndex)
        $rfc1918 = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction Stop |
            Where-Object { $physIf -contains $_.InterfaceIndex -and $_.IPAddress -match '^(10\.|172\.(1[6-9]|2\d|3[01])\.|192\.168\.)' })
        if ($rfc1918.Count -gt 0) {
            $lanPresent = $true
            $lanReasons += 'private IPv4'
        }
    } catch { }

    # 3. Existing SMB shares or mapped drives mean this PC is part of a LAN
    try {
        $shares = @(Get-SmbShare -ErrorAction Stop |
            Where-Object { $_.Name -notin @('IPC$','ADMIN$','C$','D$') })
        if ($shares.Count -gt 0) { $lanPresent = $true; $lanReasons += 'local shares' }
    } catch { }
    try {
        $mapped = @(Get-PSDrive -PSProvider FileSystem -ErrorAction Stop |
            Where-Object { $_.DisplayRoot -like '\\*' })
        if ($mapped.Count -gt 0) { $lanPresent = $true; $lanReasons += 'mapped drives' }
    } catch { }
}

if ($lanPresent) {
    Log ('  LAN detected ({0}) - keeping discovery services ON' -f ($lanReasons -join ', ')) 'Green'
    # FDResPub publishes this PC; fdPHost + SSDP + UPnP discover other PCs.
    foreach ($svc in @('FDResPub','fdPHost','SSDPSRV','upnphost')) {
        $w = Get-CimInstance Win32_Service -Filter ("Name='{0}'" -f $svc) -ErrorAction SilentlyContinue
        if (-not $w) { continue }
        if (-not $svcOriginal.ContainsKey($svc)) { $svcOriginal[$svc] = [int](Get-SvcStartValue $svc) }
        $wantStart = if ($svc -in @('FDResPub','fdPHost')) { 2 } else { 3 }
        if ($DryRun) {
            Log ('  [DRY] KEEP {0} at start {1} (LAN discovery)' -f $svc, $wantStart) 'DarkGray'
        } else {
            if ((Get-SvcStartValue $svc) -ne $wantStart) {
                & sc.exe config $svc start= $(if ($wantStart -eq 2) { 'auto' } else { 'demand' }) 2>&1 | Out-Null
            }
            if ($w.State -ne 'Running') { Start-Service -Name $svc -ErrorAction SilentlyContinue }
        }
        $now = Get-Service -Name $svc -ErrorAction SilentlyContinue
        Log ('  KEEP  {0,-12} {1,-9} LAN discovery' -f $svc, $now.Status) 'Green'
    }
} else {
    Log '  No LAN detected - SSDP / UPnP discovery will be slimmed' 'DarkGray'
    Set-SvcStart 'SSDPSRV' 'disabled' 'no LAN - SSDP discovery'
    Set-SvcStart 'upnphost' 'disabled' 'no LAN - UPnP host'
}

Log '-- Telemetry / diagnostics / error reporting --'
Set-SvcStart 'DiagTrack' 'disabled' 'telemetry upload'
Set-SvcStart 'dmwappushservice' 'disabled' 'WAP push'
Set-SvcStart 'diagnosticshub.standardcollector.service' 'disabled' 'diagnostics collector'
Set-SvcStart 'WerSvc' 'disabled' 'error reporting'
Set-SvcStart 'DPS' 'disabled' 'diagnostic policy'
Set-SvcStart 'PcaSvc' 'disabled' 'compat assistant'
Set-SvcStart 'wisvc' 'disabled' 'insider service'

Log '-- Consumer / cloud / notifications --'
if ($KeepNotifications) {
    Log '  KEEP  WpnService (requested -KeepNotifications)' 'DarkGray'
} else {
    Set-SvcStart 'WpnService' 'disabled' 'push notifications'
}
Set-SvcStart 'CDPSvc' 'disabled' 'connected devices platform'
Set-SvcStart 'WpcMonSvc' 'disabled' 'parental controls'
Set-SvcStart 'MapsBroker' 'disabled' 'offline maps'
Set-SvcStart 'lfsvc' 'disabled' 'geolocation'
Set-SvcStart 'PhoneSvc' 'disabled' 'telephony/TAPI'
Set-SvcStart 'AJRouter' 'disabled' 'AllJoyn router'
Set-SvcStart 'WMPNetworkSvc' 'disabled' 'media sharing'
Set-SvcStart 'RetailDemo' 'disabled' 'retail demo'
Set-SvcStart 'icssvc' 'disabled' 'mobile hotspot'
Set-SvcStart 'SDRSVC' 'disabled' 'windows backup'
Set-SvcStart 'TrkWks' 'disabled' 'link tracking'
Set-SvcStart 'KtmRm' 'disabled' 'KTM resource manager'

Log '-- WCF / MSMQ / enterprise --'
Set-SvcStart 'NetTcpPortSharing' 'disabled' 'WCF port sharing'
Set-SvcStart 'NetTcpActivator' 'disabled' 'WCF TCP'
Set-SvcStart 'NetPipeActivator' 'disabled' 'WCF pipe'
Set-SvcStart 'NetMsmqActivator' 'disabled' 'MSMQ'
Set-SvcStart 'AppVClient' 'disabled' 'App-V'

Log '-- Remote access / legacy (security) --'
# SSDPSRV and upnphost are handled by the LAN-detection block above.
Set-SvcStart 'RemoteRegistry' 'disabled' 'remote registry'
Set-SvcStart 'RemoteAccess' 'disabled' 'RRAS'
Set-SvcStart 'seclogon' 'disabled' 'secondary logon'
Set-SvcStart 'Fax' 'disabled' 'fax'
Set-SvcStart 'Bonjour Service' 'disabled' 'bonjour/mDNS'
Set-SvcStart 'NvTelemetryContainer' 'disabled' 'nvidia telemetry'

if (-not $KeepPrintSpooler) { Set-SvcStart 'Spooler' 'disabled' 'printing (gaming PC)' }
else { Log '  KEEP  Spooler (requested)' 'DarkGray' }

if (-not $KeepWindowsSearch) {
    Set-SvcStart 'WSearch' 'disabled' 'indexing off (resource saving)'
} else {
    Log '  KEEP  WSearch (requested)' 'DarkGray'
    # Search is kept, but its indexer processes still yield CPU to games
    foreach ($exe in @('SearchIndexer.exe','SearchProtocolHost.exe','SearchFilterHost.exe')) {
        $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\' + $exe + '\PerfOptions'
        Set-Reg $k 'CpuPriorityClass' 1
        Set-Reg $k 'IoPriority' 1
        Set-Reg $k 'PagePriority' 1
    }
    Log '  Search indexer processes -> Idle CPU priority (IFEO)' 'DarkGray'
}

# SysMain: disable on SSD, keep on HDD (prefetch helps app launch on spinning disks)
$sysMainDecision = 'keep'
if ($DisableSysMain) { $sysMainDecision = 'off' }
else {
    try {
        $sysDisk = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq (Get-Partition -DriveLetter ($env:SystemDrive -replace ':','') -ErrorAction Stop).DiskNumber } | Select-Object -First 1
        if ($sysDisk -and $sysDisk.MediaType -eq 'SSD') { $sysMainDecision = 'off' }
    } catch { }
}
if ($sysMainDecision -eq 'off') { Set-SvcStart 'SysMain' 'disabled' 'SSD - prefetch not needed' }
else { Log '  KEEP  SysMain (HDD detected)' 'DarkGray' }

# Tablet input: disable when there is no touch screen, pen or drawing tablet
$hasTouch = $false
try {
    $hasTouch = [bool](Get-PnpDevice -ErrorAction SilentlyContinue |
        Where-Object { $_.Status -eq 'OK' -and $_.FriendlyName -match 'touch screen|HID-compliant pen|Pen device|Wacom|digitizer' } | Select-Object -First 1)
} catch { }
if (-not $hasTouch) { Set-SvcStart 'TabletInputService' 'disabled' 'no touch/pen' }
else { Log '  KEEP  TabletInputService (touch/pen hardware detected)' 'DarkGray' }

# ---- Hardware-adaptive: only disable what the machine does not have ----
Log '-- Hardware-adaptive (hardware not present) --'
$hasWifi = $false
try {
    $hasWifi = [bool](Get-NetAdapter -Physical -ErrorAction SilentlyContinue |
        Where-Object { $_.PhysicalMediaType -match '802\.11' -or $_.InterfaceDescription -match 'Wireless|Wi-Fi|WLAN' } | Select-Object -First 1)
} catch { }
if (-not $hasWifi) {
    Set-SvcStart 'WlanSvc' 'disabled' 'no WiFi adapter'
    Set-SvcStart 'RmSvc' 'disabled' 'no radio hardware'
} else { Log '  KEEP  WlanSvc (WiFi adapter detected)' 'DarkGray' }

$hasBt = $false
try {
    $hasBt = [bool](Get-PnpDevice -Class Bluetooth -ErrorAction SilentlyContinue | Where-Object Status -eq 'OK' | Select-Object -First 1)
} catch { }
if (-not $hasBt) {
    Set-SvcStart 'bthserv' 'disabled' 'no Bluetooth'
    Set-SvcStart 'BTAGService' 'disabled' 'no Bluetooth audio'
    Set-SvcStart 'BthAvctpSvc' 'disabled' 'no Bluetooth AVRCP'
} else { Log '  KEEP  Bluetooth services (adapter detected)' 'DarkGray' }

if (-not $hasCam) {
    Set-SvcStart 'FrameServer' 'disabled' 'no camera'
    Set-SvcStart 'FrameServerMonitor' 'disabled' 'no camera'
} else { Log '  KEEP  Camera services (camera detected)' 'DarkGray' }

$hasScan = $false
try {
    $hasScan = [bool](Get-PnpDevice -Class Image -ErrorAction SilentlyContinue | Where-Object Status -eq 'OK' | Select-Object -First 1)
} catch { }
if (-not $hasScan) { Set-SvcStart 'stisvc' 'disabled' 'no scanner' }

$hasBio = $false
try {
    $hasBio = [bool](Get-PnpDevice -Class Biometric -ErrorAction SilentlyContinue | Where-Object Status -eq 'OK' | Select-Object -First 1)
} catch { }
if (-not $hasBio) { Set-SvcStart 'WbioSrvc' 'disabled' 'no fingerprint/iris' }

$hasWwan = $false
try {
    $hasWwan = [bool](Get-NetAdapter -Physical -ErrorAction SilentlyContinue |
        Where-Object { $_.InterfaceDescription -match 'WWAN|Mobile Broadband|Cellular|\bLTE\b' } | Select-Object -First 1)
} catch { }
if (-not $hasWwan) { Set-SvcStart 'WwanSvc' 'disabled' 'no cellular modem' }
else { Log '  KEEP  WwanSvc (cellular adapter detected)' 'DarkGray' }

$hasSensor = $false
try { $hasSensor = [bool](Get-PnpDevice -Class Sensor -ErrorAction SilentlyContinue | Where-Object Status -eq 'OK' | Select-Object -First 1) } catch { }
if (-not $hasSensor -and -not $hasTouch) {
    Set-SvcStart 'SensorService' 'disabled' 'no sensors'
    Set-SvcStart 'SensrSvc' 'disabled' 'no sensors'
} else { Log '  KEEP  Sensor services (sensor / touch hardware detected)' 'DarkGray' }

Log '-- Extra (gaming-only, remote/legacy) --'
Set-SvcStart 'WinRM' 'disabled' 'remote management'
Set-SvcStart 'TapiSrv' 'disabled' 'telephony (PhoneSvc off)'
Set-SvcStart 'WorkFoldersSvc' 'disabled' 'work folders'
Set-SvcStart 'SmsRouter' 'disabled' 'SMS router'
Set-SvcStart 'SEMgrSvc' 'disabled' 'NFC payments'
$hasSmartCard = $false
try { $hasSmartCard = [bool](Get-PnpDevice -Class SmartCardReader -ErrorAction SilentlyContinue | Where-Object Status -eq 'OK' | Select-Object -First 1) } catch { }
if (-not $hasSmartCard) {
    Set-SvcStart 'SCardSvr' 'disabled' 'no smart card reader'
    Set-SvcStart 'ScDeviceEnum' 'disabled' 'no smart card reader'
} else { Log '  KEEP  Smart Card services (reader detected)' 'DarkGray' }
Set-SvcStart 'TieringEngineService' 'disabled' 'storage tiers'
Set-SvcStart 'DmEnrollmentSvc' 'disabled' 'MDM enrollment'
Set-SvcStart 'diagsvc' 'disabled' 'diagnostic execution'
Set-SvcStart 'WdiServiceHost' 'disabled' 'diagnostics host'
Set-SvcStart 'WdiSystemHost' 'disabled' 'diagnostics system host'
Set-SvcStart 'WalletService' 'disabled' 'wallet'
Set-SvcStart 'AssignedAccessManagerSvc' 'disabled' 'kiosk assigned access'
if ($SkipTimeTune) { Log '  KEEP  tzautoupdate (-SkipTimeTune)' 'DarkGray' }
else { Set-SvcStart 'tzautoupdate' 'disabled' 'auto timezone (IST is set by this script)' }
Set-SvcStart 'autotimesvc' 'disabled' 'cellular time sync'
Set-SvcStart 'SharedRealitySvc' 'disabled' 'spatial perception'
Set-SvcStart 'MixedRealityOpenXRSvc' 'disabled' 'mixed reality OpenXR'
Set-SvcStart 'CscService' 'disabled' 'offline files'
Set-SvcStart 'TroubleshootingSvc' 'disabled' 'recommended troubleshooting'

if (-not $KeepBrowserUpdaters) {
    Log '-- Browser / Java updaters (pruned by default) --'
    Set-SvcStart 'edgeupdate' 'disabled' 'edge updater'
    Set-SvcStart 'edgeupdatem' 'disabled' 'edge updater'
    Set-SvcStart 'MicrosoftEdgeElevationService' 'disabled' 'edge elevation'
    Set-SvcStart 'gupdate' 'disabled' 'chrome updater'
    Set-SvcStart 'gupdatem' 'disabled' 'chrome updater'
    Set-SvcStart 'GoogleChromeElevationService' 'disabled' 'chrome elevation'
    Set-SvcStart 'GoogleUpdater*' 'disabled' 'google updater'
    Set-SvcStart 'JavaQuickStarterService' 'disabled' 'java quick starter'
    $upCount = 0; $upFail = 0
    foreach ($t in @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -match 'EdgeUpdate|GoogleUpdate|GoogleUpdater|Java' })) {
        $r = Disable-TaskSafe $t
        if ($r -eq 'off') { $upCount++ } elseif ($r -eq 'failed') { $upFail++ }
    }
    # Section 4 already wrote tasks-backup.json, so merge these additions now
    if (-not $DryRun -and $tasksDisabledList.Count -gt 0) {
        $tasksDisabledList | ConvertTo-Json | Set-Content -Path $taskBakFile -Encoding UTF8
    }
    Log ('  {0} updater scheduled tasks disabled' -f $upCount)
    if ($upFail -gt 0) { Log ('  {0} updater task(s) could not be disabled (protected by Windows)' -f $upFail) 'DarkYellow' }
}

if ($KeepWindowsUpdate) {
    Log '-- Windows Update kept fully working (-KeepWindowsUpdate)' 'DarkGray'
} else {
    Log '-- Windows Update (disabled by default) --'
    Set-SvcStart 'wuauserv' 'disabled' 'windows update'
    Set-SvcStart 'UsoSvc' 'disabled' 'update orchestrator'
    Set-SvcStart 'WaaSMedicSvc' 'disabled' 'update medic'
    Set-SvcStart 'DoSvc' 'disabled' 'delivery optimization'
    if (-not $DryRun -and (Get-SvcStartValue 'WaaSMedicSvc') -ne 4) {
        Log '  Note: WaaSMedicSvc is Windows-protected and stays enabled; policy + wuauserv/UsoSvc keep updates off.' 'DarkGray'
    }
    try {
        $wuPrefixes = @(
            '\Microsoft\Windows\InstallService\',
            '\Microsoft\Windows\UpdateOrchestrator\',
            '\Microsoft\Windows\UpdateAssistant\',
            '\Microsoft\Windows\WaaSMedic\',
            '\Microsoft\Windows\WindowsUpdate\',
            '\Microsoft\WindowsUpdate\'
        )
        $wuCount = 0; $wuFail = 0
        foreach ($t in @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $tp = $_.TaskPath; @($wuPrefixes | Where-Object { $tp -like ($_ + '*') }).Count -gt 0 })) {
            $r = Disable-TaskSafe $t
            if ($r -eq 'off') { $wuCount++ } elseif ($r -eq 'failed') { $wuFail++ }
        }
        if (-not $DryRun -and $tasksDisabledList.Count -gt 0) {
            $tasksDisabledList | ConvertTo-Json | Set-Content -Path $taskBakFile -Encoding UTF8
        }
        Log ('  {0} Windows Update scheduled tasks disabled' -f $wuCount)
        if ($wuFail -gt 0) { Log ('  {0} update task(s) are protected by Windows (left as-is)' -f $wuFail) 'DarkYellow' }
    } catch {
        Log '  WU task scan skipped (scheduler unavailable)' 'DarkYellow'
    }
    # Policies: no auto update/reboot, no WU drivers, no continuous innovation
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoUpdate' 1
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'AUOptions' 1
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoRebootWithLoggedOnUsers' 1
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ExcludeWUDriversInQualityUpdate' 1
    Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching' 'SearchOrderConfig' 0
    Set-Reg 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' 'IsContinuousInnovationOptedIn' 0
    Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config' 'DODownloadMode' 0
    Log '  Windows Update policies set (no auto update, no WU drivers)'
}

Log ('-- {0} service settings applied --' -f $script:Changed) 'Cyan'

# ================================================================ 7. NETWORK
Section 'Internet / network tuning'

function Net([string]$cmd) {
    $out = & cmd.exe /c $cmd 2>&1
    Log ('  > {0}' -f $cmd) 'DarkGray'
    if ($out) { foreach ($l in $out) { if ($l -and $l -notmatch '^\s*$') { Log ('    {0}' -f $l.Trim()) 'DarkGray' } } }
}

if ($DryRun) {
    Log '  [DRY] netsh interface / proxy / DNS-flush commands skipped' 'DarkGray'
} else {
    Net 'netsh int tcp set global autotuninglevel=normal'
    Net 'netsh int tcp set global rss=enabled'
    Net 'netsh int tcp set global ecncapability=disabled'
    Net 'netsh int tcp set global timestamps=disabled'
    Net 'netsh winhttp reset proxy'
    Net 'ipconfig /flushdns'
}

# --- DNS: Google Public DNS by default (IP address is NEVER changed) -----
# Default resolvers are 8.8.8.8 + 8.8.4.4; pass -AutoDns to probe
# well-known resolvers on TCP/53 and use the two fastest instead. The
# currently configured DNS is kept as a fallback so local/LAN names resolve.
if ($SkipDns) {
    Log '  DNS change skipped (-SkipDns)' 'DarkGray'
} else {
    function Test-DnsTcp {
        param([string]$Address, [int]$TimeoutMs = 600)
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $client = $null
        try {
            $client = New-Object System.Net.Sockets.TcpClient
            $ar = $client.BeginConnect($Address, 53, $null, $null)
            if (-not $ar.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) { return 9999 }
            $client.EndConnect($ar)
            $sw.Stop()
            return [int]$sw.Elapsed.TotalMilliseconds
        } catch { return 9999 }
        finally { if ($client) { $client.Close() } }
    }

    $dnsRanks = @()
    if ($AutoDns) {
        $dnsPool = @('1.1.1.1','1.0.0.1','8.8.8.8','8.8.4.4','9.9.9.9','208.67.222.222')
        foreach ($ip in $dnsPool) {
            $rank = [PSCustomObject]@{ IP = $ip; Ms = (Test-DnsTcp -Address $ip) }
            $dnsRanks += $rank
        }
        $best = @($dnsRanks | Where-Object { $_.Ms -lt 9999 } | Sort-Object Ms | Select-Object -First 2 -ExpandProperty IP)
    } else {
        # Google Public DNS is the default: fast anycast, DNSSEC, filtered
        $best = @('8.8.8.8', '8.8.4.4')
        Log '  Default DNS -> Google (8.8.8.8, 8.8.4.4); pass -AutoDns to probe the fastest' 'DarkGray'
    }

    if ($best.Count -eq 0) {
        Log '  No public DNS reachable right now - DNS left unchanged' 'DarkYellow'
    } else {
        $nets = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue |
            Where-Object { $_.Status -eq 'Up' } |
            Where-Object { (Get-NetIPConfiguration -InterfaceIndex $_.InterfaceIndex -ErrorAction SilentlyContinue).IPv4DefaultGateway })
        $dnsBackup = @()
        foreach ($nic in $nets) {
            try {
                $old = @(Get-DnsClientServerAddress -InterfaceIndex $nic.InterfaceIndex -AddressFamily IPv4 -ErrorAction Stop |
                    Select-Object -ExpandProperty ServerAddresses |
                    Where-Object { $_ -match '^\d+\.\d+\.\d+\.\d+$' -and $_ -ne '0.0.0.0' })
                # DHCP-assigned DNS must be restored as DHCP, not as static servers
                $ifKey = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($nic.InterfaceGuid)"
                $staticNs = (Get-ItemProperty -Path $ifKey -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer
                $dhcpNs = (Get-ItemProperty -Path $ifKey -Name 'DhcpNameServer' -ErrorAction SilentlyContinue).DhcpNameServer
                $wasDhcp = ((-not $staticNs) -and $dhcpNs)
                $dnsBackup += [PSCustomObject]@{ InterfaceIndex = $nic.InterfaceIndex; Name = $nic.Name; Servers = $old; Dhcp = [bool]$wasDhcp }
                $local = @($old | Where-Object { $_ -match '^(10\.|172\.(1[6-9]|2\d|3[01])\.|192\.168\.|127\.)' })
                $final = @()
                if ($DnsKeepLocalFirst -and $local.Count -gt 0) { $final += $local[0] }
                $final += $best
                if (-not $DnsKeepLocalFirst) { $final += $local }
                $final = @($final | Select-Object -Unique)
                if ($DryRun) {
                    Log ('  [DRY] DNS on {0}: {1}' -f $nic.Name, ($final -join ', ')) 'DarkGray'
                } else {
                    Set-DnsClientServerAddress -InterfaceIndex $nic.InterfaceIndex -ServerAddresses $final -ErrorAction Stop
                    $dnsNote = if ($local.Count -gt 0) { '(IPv4 address untouched, local DNS kept as fallback)' } else { '(IPv4 address untouched, no local DNS was configured)' }
                    Log ('  DNS on {0}: {1}  {2}' -f $nic.Name, ($final -join ', '), $dnsNote) 'Green'
                }
            } catch {
                Log ('  DNS tweak skipped for {0}: {1}' -f $nic.Name, $_.Exception.Message) 'DarkYellow'
            }
        }
        if ($dnsBackup.Count -gt 0 -and -not $DryRun -and -not (Test-Path (Join-Path $BakDir 'dns-backup.json'))) {
            $dnsBackup | ConvertTo-Json -Depth 3 | Set-Content -Path (Join-Path $BakDir 'dns-backup.json') -Encoding UTF8
        }
        if ($AutoDns) {
            Log ('  Fastest resolvers: {0}' -f (($dnsRanks | Sort-Object Ms | Select-Object -First 3 | ForEach-Object { '{0}={1}ms' -f $_.IP, $_.Ms }) -join ', ')) 'DarkGray'
        }
        if (-not $DryRun) { Net 'ipconfig /flushdns' }
    }
}

# QoS: reserved bandwidth 0 -> nothing held back from games or LAN transfers
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Psched' 'NonBestEffortLimit' 0

# Nagle off on every active NIC (lower latency, no impact on LAN throughput)
$tcpIf = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces'
$nagleCount = 0
try {
    Get-ChildItem $tcpIf -ErrorAction Stop | ForEach-Object {
        $props = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
        $ip = $props.DhcpIPAddress
        if (-not $ip) { $ip = ($props.IPAddress | Where-Object { $_ -match '^\d+\.\d+\.\d+\.\d+$' } | Select-Object -First 1) }
        if ($ip -and $ip -ne '0.0.0.0') {
            Set-Reg $_.PSPath 'TcpAckFrequency' 1
            Set-Reg $_.PSPath 'TCPNoDelay' 1
            Set-Reg $_.PSPath 'TcpDelAckTicks' 0
            $nagleCount++
        }
    }
} catch { }
if ($DryRun) { Log ('  [DRY] Nagle would be disabled on {0} interface(s)' -f $nagleCount) 'DarkGray' }
else { Log ('  Nagle disabled on {0} interface(s)' -f $nagleCount) 'Green' }

# NIC power saving off (fixes packet drops / random latency spikes)
if ($DryRun) {
    Log '  [DRY] NIC power saving tweaks skipped' 'DarkGray'
} else {
    try {
        Get-NetAdapter -Physical -ErrorAction Stop | ForEach-Object {
            try { $pm = $_ | Get-NetAdapterPowerManagement -ErrorAction SilentlyContinue; if ($pm) { $pm.AllowComputerToTurnOffDevice = 'Disabled'; $pm | Set-NetAdapterPowerManagement -ErrorAction Stop } } catch { }
            try { Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Energy Efficient Ethernet' -DisplayValue 'Disabled' -ErrorAction Stop | Out-Null } catch { }
            try { Disable-NetAdapterRsc -Name $_.Name -ErrorAction Stop | Out-Null } catch { }
        }
        Log '  NIC power saving off (all physical adapters)' 'Green'
    } catch { Log '  NIC power tweak skipped (cmdlet not available)' 'DarkYellow' }
}

# Delivery Optimization: no LAN peering, keep the LAN free for file transfers
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 0
Log '  Delivery Optimization peering OFF (LAN free for file transfer)'

# SMB1: off for security (server + optional feature), SMB2/3 stay on so Linux
# and Windows shares keep working. Keep it if an SMB 1.5 connection is in use.
if ($KeepSMB1) {
    Log '  KEEP SMB1 (requested with -KeepSMB1)' 'DarkGray'
} else {
    $smb1InUse = $false
    try {
        $smb1InUse = [bool](Get-SmbConnection -ErrorAction Stop |
            Where-Object { $_.Dialect -eq '1.5' } | Select-Object -First 1)
    } catch { }
    if ($smb1InUse) {
        Log '  KEEP SMB1 - an active SMB 1.5 connection was detected' 'DarkYellow'
    } else {
        # Back up the SMB1 flag so Revert.ps1 can put it back
        $smbReg = 'HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'
        if (-not $DryRun -and (Test-Path ('HKLM:\' + $smbReg)) -and -not (Test-Path (Join-Path $BakDir 'smb1.reg'))) {
            & reg.exe export $smbReg (Join-Path $BakDir 'smb1.reg') /y 2>&1 | Out-Null
        }
        if ($DryRun) {
            Log '  [DRY] SMB1 would be disabled (server + optional feature)' 'DarkGray'
        } else {
            try {
                Set-SmbServerConfiguration -EnableSMB1Protocol $false -Force -ErrorAction Stop
                # The SMB1 client lives in the SMB1Protocol optional feature; record its state first
                $smbFeat = Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -ErrorAction SilentlyContinue
                if ($smbFeat -and $smbFeat.State -eq 'Enabled') {
                    Set-Content -Path (Join-Path $BakDir 'smb1-feature.txt') -Value 'Enabled' -Encoding ASCII
                    Disable-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -NoRestart -ErrorAction Stop | Out-Null
                    Log '  SMB1 disabled (server + client feature); SMB2/3 enabled (LAN shares OK)' 'Green'
                } else {
                    Log '  SMB1 disabled, SMB2/3 enabled (LAN shares OK)' 'Green'
                }
            } catch { Log ('  SMB configuration skipped: {0}' -f $_.Exception.Message) 'DarkYellow' }
        }
    }
}

# Keep network discovery and file sharing allowed for LAN transfers
if ($DryRun) {
    Log '  [DRY] firewall rule changes skipped' 'DarkGray'
} else {
    try {
        # Private/Domain profiles only: Public-profile rules stay off
        Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752' -ErrorAction Stop |
            Where-Object { $_.Profile -match 'Domain|Private' } | Enable-NetFirewallRule -ErrorAction SilentlyContinue
        Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' -ErrorAction Stop |
            Where-Object { $_.Profile -match 'Domain|Private' } | Enable-NetFirewallRule -ErrorAction SilentlyContinue
        Log '  Firewall: Network Discovery + File Sharing allowed on Private/Domain (LAN transfer)' 'Green'
    } catch { Log '  Firewall rule tweak skipped' 'DarkYellow' }
}

# ================================================================ 8. EXPLORER + ICON CACHE
Section 'Icon / thumbnail cache + Explorer restart'
if ($DryRun) {
    Log '  [DRY] icon cache rebuild + Explorer restart skipped' 'DarkGray'
} else {
    $winlogon = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
    $hadAutoRestart = $false
    $autoRestart = 1
    try {
        $ar = Get-ItemPropertyValue $winlogon 'AutoRestartShell' -ErrorAction Stop
        $autoRestart = [int]$ar
        $hadAutoRestart = $true
    } catch { }
    try {
        # Explorer would auto-restart while deleting and lock the files again
        Set-ItemProperty -Path $winlogon -Name 'AutoRestartShell' -Value 0 -Type DWord -ErrorAction SilentlyContinue
        Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
        for ($i = 0; $i -lt 20; $i++) {
            if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { break }
            Start-Sleep -Milliseconds 250
        }
        $removed = 0; $left = 0; $freed = 0
        foreach ($cd in @("$env:LOCALAPPDATA\Microsoft\Windows\Explorer", "$env:LOCALAPPDATA")) {
            if (-not (Test-Path $cd)) { continue }
            Get-ChildItem $cd -Force -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -match '^(iconcache|thumbcache).*\.db$|^IconCache\.db$' } |
                ForEach-Object {
                    $file = $_; $len = $file.Length; $done = $false
                    for ($attempt = 0; $attempt -lt 4 -and -not $done; $attempt++) {
                        try { Remove-Item $file.FullName -Force -ErrorAction Stop; $done = $true }
                        catch { Start-Sleep -Milliseconds 300 }
                    }
                    if ($done) { $freed += $len; $removed++ } else { $left++ }
                }
        }
        Log ('  Icon + thumbnail cache rebuilt: {0} files cleared, {1:N0} MB freed' -f $removed, ($freed / 1MB)) 'Green'
        if ($left -gt 0) { Log ('  {0} cache file(s) were still locked and will refresh on reboot' -f $left) 'DarkYellow' }
    } catch {
        Log ('  Icon cache rebuild error: {0}' -f $_.Exception.Message) 'DarkYellow'
    } finally {
        if ($hadAutoRestart) {
            Set-ItemProperty -Path $winlogon -Name 'AutoRestartShell' -Value $autoRestart -Type DWord -ErrorAction SilentlyContinue
        } else {
            Remove-ItemProperty -Path $winlogon -Name 'AutoRestartShell' -ErrorAction SilentlyContinue
        }
        if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
        Start-Sleep -Seconds 1
        Log '  Explorer restarted (tweaks + fresh icons)' 'Green'
    }
}

# ================================================================ 9. REVERT
Section 'Backup + Revert script'

if ($DryRun) {
    Log '  Dry-run: backups and Revert.ps1 left untouched (logs only).' 'DarkGray'
} else {
    $jsonPath = Join-Path $BakDir 'services-backup.json'
    $rows = @()
    foreach ($k in $svcOriginal.Keys) { $rows += [PSCustomObject]@{ Name = $k; Start = $svcOriginal[$k] } }
    $rows | ConvertTo-Json -Depth 3 | Set-Content -Path $jsonPath -Encoding UTF8
    Log ('  Service state saved: {0} entries -> {1}' -f $rows.Count, $jsonPath) 'Green'

    # Keys this run created are remembered so Revert can delete them again
    $createdFile = Join-Path $BakDir 'created-reg-paths.json'
    $createdAll = [System.Collections.Generic.List[string]]::new()
    if (Test-Path $createdFile) {
        try { foreach ($c in @(Get-Content $createdFile -Raw | ConvertFrom-Json)) { if ($c) { $createdAll.Add([string]$c) } } } catch { }
    }
    foreach ($c in $script:CreatedRegPaths) { if (-not $createdAll.Contains($c)) { $createdAll.Add($c) } }
    if ($createdAll.Count -gt 0) {
        $createdAll | ConvertTo-Json | Set-Content -Path $createdFile -Encoding UTF8
        Log ('  Created-key list saved: {0} entries' -f $createdAll.Count) 'Green'
    }

    # Values this run added to pre-existing keys are remembered so Revert removes them
    $createdValFile = Join-Path $BakDir 'created-reg-values.json'
    $valuesAll = [System.Collections.Generic.List[string]]::new()
    if (Test-Path $createdValFile) {
        try { foreach ($c in @(Get-Content $createdValFile -Raw | ConvertFrom-Json)) { if ($c) { $valuesAll.Add([string]$c) } } } catch { }
    }
    foreach ($c in $script:CreatedRegValues) { if (-not $valuesAll.Contains($c)) { $valuesAll.Add($c) } }
    if ($valuesAll.Count -gt 0) {
        $valuesAll | ConvertTo-Json | Set-Content -Path $createdValFile -Encoding UTF8
        Log ('  Added-value list saved: {0} entries' -f $valuesAll.Count) 'Green'
    }
}

$revert = @'
# © Mayanktaker Computers & Web Development | https://mayanktaker.com
# Revert.ps1 - undo Win11 Gaming Setup (run as Administrator)
#Requires -RunAsAdministrator
$ErrorActionPreference = 'Continue'

$root = 'C:\ProgramData\Win11GamingSetup'
$logDir = Join-Path $root 'logs'
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
$revertLog = Join-Path $logDir ('revert-{0}.log' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$revertTxtRoot = Join-Path $root 'logs.txt'
$revertTxtLocal = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'logs.txt' } else { $null }

function RLog([string]$msg, [string]$color = 'Gray') {
    Write-Host $msg -ForegroundColor $color
    $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $msg)
    Add-Content -Path $revertLog -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
    Add-Content -Path $revertTxtRoot -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
    if ($revertTxtLocal -and $PSScriptRoot -ne $root -and (Test-Path $PSScriptRoot)) {
        Add-Content -Path $revertTxtLocal -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
    }
}

RLog ('=== Reverting Windows Gaming Setup ({0}) ===' -f (Get-Date)) 'Cyan'
RLog 'Created by Mayanktaker Computers & Web Development' 'Cyan'

# 1. Services
$json = Join-Path $root 'backup\services-backup.json'
if (Test-Path $json) {
    $rows = Get-Content $json -Raw | ConvertFrom-Json
    foreach ($r in $rows) {
        $v = switch ([int]$r.Start) { 0 {'boot'} 1 {'system'} 2 {'auto'} 3 {'demand'} 4 {'disabled'} default {'demand'} }
        & sc.exe config $r.Name start= $v | Out-Null
        RLog ("  restored {0} -> {1}" -f $r.Name, $v) 'Green'
    }
} else {
    RLog "  services-backup.json not found: $json" 'Yellow'
}

# 2a. Values this setup added to keys that already existed
$createdVals = Join-Path $root 'backup\created-reg-values.json'
if (Test-Path $createdVals) {
    try {
        foreach ($cv in @(Get-Content $createdVals -Raw | ConvertFrom-Json)) {
            if (-not $cv) { continue }
            $parts = ([string]$cv) -split '\|', 2
            if ($parts.Count -ne 2) { continue }
            $psKey = $parts[0] -replace '^HKLM\\', 'HKLM:\' -replace '^HKCU\\', 'HKCU:\'
            if (Test-Path -LiteralPath $psKey) {
                Remove-ItemProperty -LiteralPath $psKey -Name $parts[1] -Force -ErrorAction SilentlyContinue
                RLog ("  removed value added by setup: {0} -> {1}" -f $parts[0], $parts[1]) 'Green'
            }
        }
    } catch {
        RLog ("  added-value cleanup failed: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

# 2. Registry backups
Get-ChildItem (Join-Path $root 'backup') -Filter '*.reg' -ErrorAction SilentlyContinue | ForEach-Object {
    & reg.exe import $_.FullName 2>&1 | Out-Null
    RLog ("  imported {0}" -f $_.Name) 'Green'
}

# 2b. Registry keys the setup created (they were never exported)
$createdJson = Join-Path $root 'backup\created-reg-paths.json'
if (Test-Path $createdJson) {
    try {
        foreach ($c in @(Get-Content $createdJson -Raw | ConvertFrom-Json)) {
            $psKey = ([string]$c) -replace '^HKLM\\', 'HKLM:\' -replace '^HKCU\\', 'HKCU:\'
            if ($c -and (Test-Path -LiteralPath $psKey)) {
                & reg.exe delete $c /f 2>&1 | Out-Null
                RLog ("  removed created key: {0}" -f $c) 'Green'
            }
        }
    } catch {
        RLog ("  created-key removal failed: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

# 3. Power scheme & hibernation
$pSchemeFile = Join-Path $root 'backup\power-scheme.txt'
if (Test-Path $pSchemeFile) {
    try {
        $scheme = (Get-Content $pSchemeFile -Raw).Trim()
        if ($scheme) {
            & powercfg.exe /setactive $scheme 2>&1 | Out-Null
            RLog ("  restored power scheme -> {0}" -f $scheme) 'Green'
        }
    } catch {
        RLog ("  power scheme restore failed: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

# 3b. Hibernation + Fast Startup: restore exactly what was there before
$hibJson = Join-Path $root 'backup\hibernation-state.json'
$hibState = $null
if (Test-Path $hibJson) {
    try { $hibState = Get-Content $hibJson -Raw | ConvertFrom-Json } catch { }
}
if ($hibState -and $hibState.HibernationOn -eq $true) {
    & powercfg.exe /h on 2>&1 | Out-Null
    RLog "  hibernation re-enabled (it was on before)" 'Green'
} else {
    RLog "  hibernation left off (it was off before)" 'DarkGray'
}
if ($hibState -and $null -ne $hibState.FastStartupOn) {
    try {
        $fsVal = 0
        if ($hibState.FastStartupOn -eq $true) { $fsVal = 1 }
        New-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -Name 'HiberbootEnabled' -Value $fsVal -PropertyType DWord -Force -ErrorAction Stop | Out-Null
        RLog ("  Fast Startup restored -> {0}" -f $(if ($fsVal -eq 1) { 'on' } else { 'off' })) 'Green'
    } catch {
        RLog ("  Fast Startup restore failed: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

# 3c. Power schemes the setup created are removed again (never the active one)
$createdScheme = Join-Path $root 'backup\power-created.txt'
if (Test-Path $createdScheme) {
    try {
        $activeGuid = [regex]::Match(((powercfg /getactivescheme) -join ' '), '[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}').Value
        foreach ($cg in @(Get-Content $createdScheme | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ -match '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' })) {
            if ($cg -ne $activeGuid) {
                & powercfg.exe /delete $cg 2>&1 | Out-Null
                RLog ("  removed power scheme created by setup: {0}" -f $cg) 'Green'
            }
        }
        Remove-Item $createdScheme -Force -ErrorAction SilentlyContinue
    } catch {
        RLog ("  created power scheme cleanup failed: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

# 4. SMB1 configuration (server only re-enabled when it was on before)
$smbReg = Join-Path $root 'backup\smb1.reg'
if (Test-Path $smbReg) {
    & reg.exe import $smbReg 2>&1 | Out-Null
    $smbWasOn = $false
    try { $smbWasOn = [bool](Select-String -Path $smbReg -Pattern '"SMB1"=dword:00000001' -Quiet) } catch { }
    if ($smbWasOn) {
        try { Set-SmbServerConfiguration -EnableSMB1Protocol $true -Force -ErrorAction SilentlyContinue } catch { }
        RLog "  SMB1 server restored (it was enabled before)" 'Green'
    } else {
        RLog "  SMB1 stayed disabled (it was off before)" 'DarkGray'
    }
}
$smbFeatBak = Join-Path $root 'backup\smb1-feature.txt'
if (Test-Path $smbFeatBak) {
    try {
        Enable-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -NoRestart -ErrorAction Stop | Out-Null
        RLog "  SMB1 client feature re-enabled (it was on before)" 'Green'
    } catch {
        RLog ("  SMB1 feature restore failed: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

# 5. Scheduled tasks
$taskJson = Join-Path $root 'backup\tasks-backup.json'
if (Test-Path $taskJson) {
    try {
        $tList = Get-Content $taskJson -Raw | ConvertFrom-Json
        foreach ($t in $tList) {
            $tp = (Split-Path $t -Parent).TrimEnd('\') + '\'
            $tn = Split-Path $t -Leaf
            try {
                Enable-ScheduledTask -TaskPath $tp -TaskName $tn -ErrorAction Stop | Out-Null
                RLog ("  enabled task: {0}" -f $tn) 'Green'
            } catch { }
        }
    } catch {
        RLog ("  tasks restore failed: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

# 5b. Defender task priorities: restore the values saved before tuning
$defTaskBak = Join-Path $root 'backup\defender-tasks-backup.json'
if (Test-Path $defTaskBak) {
    try {
        foreach ($d in @(Get-Content $defTaskBak -Raw | ConvertFrom-Json)) {
            try {
                $dt = Get-ScheduledTask -TaskPath $d.Path -TaskName $d.Name -ErrorAction Stop
                $st = $dt.Settings
                $st.Priority = [int]$d.Priority
                Set-ScheduledTask -TaskPath $d.Path -TaskName $d.Name -Settings $st -ErrorAction Stop | Out-Null
                RLog ("  restored task priority: {0} -> {1}" -f $d.Name, $d.Priority) 'Green'
            } catch { }
        }
    } catch {
        RLog ("  Defender task priority restore failed: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

# 5c. Startup Run entries pruned by default (-KeepBrowserUpdaters keeps them)
$runBak = Join-Path $root 'backup\run-entries-backup.json'
if (Test-Path $runBak) {
    try {
        foreach ($e in @(Get-Content $runBak -Raw | ConvertFrom-Json)) {
            try {
                if (-not (Test-Path $e.Key)) { New-Item -Path $e.Key -Force | Out-Null }
                New-ItemProperty -Path $e.Key -Name $e.Name -Value $e.Value -PropertyType ([string]$e.Type) -Force -ErrorAction Stop | Out-Null
                RLog ("  restored startup entry: {0}" -f $e.Name) 'Green'
            } catch { }
        }
    } catch {
        RLog ("  startup entry restore failed: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

# 6. DNS: restore original resolver list
$dnsBak = Join-Path $root 'backup\dns-backup.json'
if (Test-Path $dnsBak) {
    try {
        foreach ($r in @(Get-Content $dnsBak -Raw | ConvertFrom-Json)) {
            $ifIdx = [int]$r.InterfaceIndex
            # Interface indices can change across reboots: prefer the adapter name
            $ad = Get-NetAdapter -Name $r.Name -ErrorAction SilentlyContinue
            if ($ad) { $ifIdx = $ad.InterfaceIndex }
            if ($r.Dhcp -eq $true) {
                Reset-DnsClientServerAddress -InterfaceIndex $ifIdx -ErrorAction SilentlyContinue
            } elseif (@($r.Servers).Count -gt 0) {
                Set-DnsClientServerAddress -InterfaceIndex $ifIdx -ServerAddresses @($r.Servers) -ErrorAction Stop
            } else {
                Reset-DnsClientServerAddress -InterfaceIndex $ifIdx -ErrorAction SilentlyContinue
            }
            RLog ("  restored DNS on {0}" -f $r.Name) 'Green'
        }
    } catch {
        RLog ("  DNS restore failed: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

# 7. Undo search UI disable: tasks, renamed executable, owner
& schtasks.exe /Delete /TN 'SearchHost-Kill' /F 2>&1 | Out-Null
Remove-Item (Join-Path $root 'kill-searchhost.ps1') -Force -ErrorAction SilentlyContinue
$marker = Join-Path $root 'backup\searchui-disabled.json'
if (Test-Path $marker) {
    try {
        $m = Get-Content $marker -Raw | ConvertFrom-Json
        $disabled = $m.DisabledPath
        $original = $m.OriginalPath
        if ((Test-Path $disabled) -and -not (Test-Path $original)) {
            & takeown.exe /f $disabled 2>&1 | Out-Null
            & icacls.exe $disabled /grant '*S-1-5-32-544:F' 2>&1 | Out-Null
            Rename-Item -Path $disabled -NewName (Split-Path $original -Leaf) -Force -ErrorAction Stop
            & icacls.exe $original /setowner 'NT SERVICE\TrustedInstaller' 2>&1 | Out-Null
            RLog ("  restored {0}" -f $original) 'Green'
        } elseif ((Test-Path $disabled) -and (Test-Path $original)) {
            Remove-Item $disabled -Force -ErrorAction SilentlyContinue
            RLog ("  removed orphaned disabled copy: {0}" -f $disabled) 'Green'
        }
        Remove-Item $marker -Force -ErrorAction SilentlyContinue
    } catch {
        RLog ("  SearchHost restore failed: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

# 8. Defender preferences: restore the values saved before tuning
$mpBak = Join-Path $root 'backup\defender-preferences.json'
if (Get-Command Set-MpPreference -ErrorAction SilentlyContinue) {
    if (Test-Path $mpBak) {
        try {
            $p = Get-Content $mpBak -Raw | ConvertFrom-Json
            foreach ($prop in $p.PSObject.Properties) {
                try {
                    $h = @{ $prop.Name = $prop.Value }
                    & Set-MpPreference @h -ErrorAction Stop
                } catch { }
            }
            RLog "  Defender preferences restored" 'Green'
        } catch {
            RLog ("  Defender preference restore failed: {0}" -f $_.Exception.Message) 'Yellow'
        }
    } else {
        RLog "  Defender preferences: no backup found (nothing to restore)" 'DarkGray'
    }
} else {
    RLog "  Set-MpPreference not available - Defender preferences skipped" 'DarkGray'
}

# 8b. Defender exclusions added by -ExcludeGameFolders
$exBak = Join-Path $root 'backup\defender-exclusions.json'
if ((Get-Command Remove-MpPreference -ErrorAction SilentlyContinue) -and (Test-Path $exBak)) {
    try {
        $paths = @(Get-Content $exBak -Raw | ConvertFrom-Json | Where-Object { $_ })
        foreach ($ep in $paths) {
            try {
                & Remove-MpPreference -ExclusionPath ([string]$ep) -ErrorAction Stop
                RLog ("  removed Defender exclusion: {0}" -f $ep) 'Green'
            } catch {
                RLog ("  could not remove Defender exclusion (Tamper Protection on?): {0}" -f $ep) 'Yellow'
            }
        }
        Remove-Item $exBak -Force -ErrorAction SilentlyContinue
    } catch {
        RLog ("  Defender exclusion restore failed: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

RLog ''
RLog 'Revert complete. Reboot recommended.' 'Cyan'
RLog 'Note: uninstalled Store apps have to be installed again from the Store.' 'Yellow'
RLog ('Revert log: {0}' -f $revertLog) 'DarkGray'
RLog ''
RLog '════════════════════════════════════════════════════════════════════════════════' 'Cyan'
RLog '  Created with ❤️ by Mayanktaker Computers & Web Development' 'Cyan'
RLog '  Website: https://mayanktaker.com' 'Green'
RLog '════════════════════════════════════════════════════════════════════════════════' 'Cyan'
'@
$revertTargets = @(
    (Join-Path $Root 'Revert.ps1'),
    (Join-Path $ScriptDir 'Revert.ps1')
)
if ($DryRun) {
    Log '  [DRY] Revert.ps1 regeneration skipped' 'DarkGray'
} else {
    foreach ($rt in ($revertTargets | Select-Object -Unique)) {
        try { Set-Content -Path $rt -Value $revert -Encoding UTF8; Log ('  Revert script: {0}' -f $rt) 'Green' } catch { }
    }
}

# ================================================================ 10. SUMMARY
Section 'Summary'
$freeAfter = [math]::Round((Get-PSDrive -Name ($env:SystemDrive -replace ':','')).Free / 1GB, 2)
$elapsed = $script:Stopwatch.Elapsed
$elapsedStr = '{0}m {1}s' -f [math]::Floor($elapsed.TotalMinutes), $elapsed.Seconds
Log ('  System drive free space : {0} GB -> {1} GB  (+{2:N1} GB)' -f $freeBefore, $freeAfter, ($freeAfter - $freeBefore)) 'White'
Log ('  Services changed        : {0}' -f $script:Changed) 'White'
Log ('  Scheduled tasks off     : {0}' -f $taskOff) 'White'
Log ('  Store apps removed      : {0}' -f $appsRemoved) 'White'
Log ('  Windows Update          : {0}' -f $(if ($KeepWindowsUpdate) { 'kept on (-KeepWindowsUpdate)' } else { 'disabled (services + tasks + policy)' })) 'White'
Log ('  Time elapsed            : {0}' -f $elapsedStr) 'White'
Log ('  Log file                : {0}' -f $script:LogFile) 'DarkGray'
Log ('  Quick log (logs.txt)    : {0}' -f $script:LogTxtLocal) 'DarkGray'
Log ('  Revert                  : {0}' -f (Join-Path $ScriptDir 'Revert.ps1')) 'DarkGray'
Log ''
Log '  ► Please reboot so every change takes full effect.' 'Yellow'
Log ''
Log '════════════════════════════════════════════════════════════════════════════════' 'Cyan'
Log '  Created with ❤️ by Mayanktaker Computers & Web Development' 'Cyan'
Log '  Website: https://mayanktaker.com' 'Green'
Log ''
Log '  ☕ Did this setup save your FPS or rescue your PC from Windows bloat?' 'Yellow'
Log '     Fuel Mayank with a coffee: https://buymeacoffee.com/mayanktaker' 'Yellow'
Log '     (Because caffeine converts directly into higher frame rates and zero micro-stutters!)' 'DarkGray'
Log '════════════════════════════════════════════════════════════════════════════════' 'Cyan'
Log ''

if (-not $NoPause) { Read-Host 'Press Enter to close' }
