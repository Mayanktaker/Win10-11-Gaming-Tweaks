#Requires -Version 5.1
<#
    Gaming PC Setup for Windows 10 / Windows 11 (incl. 24H2/25H2/26H2)
    ----------------------------------------------------------------
    What it does:
      1) LAN sharing   : Private profile, firewall, discovery services,
                         SMB2 on / SMB1 off
                         OPEN SHARING IS OPT-IN: \\<THIS-PC>\Share (Everyone),
                         blank-password network logon and guest-share client
                         only run when you answer YES at the prompt or pass
                         -AllowOpenShare. Skipped by default.
      2) Time/date     : India Standard Time (UTC +5:30), 12-hour AM/PM,
                         NumLock ON before login and after login
      3) Power         : High performance, never sleep/hibernate, disks never off
      4) Icons         : icon cache limit + Fast Startup off + cache rebuild
                         + "GamingPC - Rebuild Icon Cache" task at every boot/logon
      5) Services      : unused services off, Windows Search -> on demand + idle
      6) Defender      : game-folder exclusions, CPU 5%, low CPU priority,
                         updates 1x/day at 04:30, Defender tasks low priority
      7) Startup apps  : Edge/Chrome startup-boost + background mode off,
                         Edge/Chrome/Java updaters and auto-start entries off
      8) Gaming        : Game Mode, GameDVR off, Nagle off, multimedia profile,
                         power throttling off, telemetry off, Win11 widgets off
      9) Windows Update: disabled (services + tasks + policy)

    Usage:
      - Double-click Run-Me.bat  (or)
      - Right-click GamingPC-Setup.ps1 -> Run with PowerShell
      The script re-launches itself as Administrator automatically.
      Log file: C:\GamingPC-Setup.log

    Optional switches:
      -AllowOpenShare       create \\<THIS-PC>\Share (Everyone access) and allow
                            blank-password / guest network logon without asking
      -SkipUpdateDisable    keep Windows Update working
      -SkipExplorerRestart  do not restart Explorer (cache clears on reboot)
      -KeepSearchIndexing   keep Windows Search on Automatic (default: Manual)

    To turn Windows Update back on later:
      Set-Service wuauserv -StartupType Automatic; Start-Service wuauserv
      Set-Service UsoSvc   -StartupType Automatic
      Remove-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Recurse
      Enable-ScheduledTask -TaskPath '\Microsoft\Windows\UpdateOrchestrator\' -TaskName '*'
#>
[CmdletBinding()]
param(
    [switch]$AllowOpenShare,
    [switch]$SkipUpdateDisable,
    [switch]$SkipExplorerRestart,
    [switch]$KeepSearchIndexing
)

$ErrorActionPreference = 'Continue'
$ProgressPreference    = 'SilentlyContinue'

# ---------------- self elevate ----------------
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    $argList = @('-NoProfile','-ExecutionPolicy','Bypass','-File', ('"' + $PSCommandPath + '"'))
    if ($AllowOpenShare)      { $argList += '-AllowOpenShare' }
    if ($SkipUpdateDisable)   { $argList += '-SkipUpdateDisable' }
    if ($SkipExplorerRestart) { $argList += '-SkipExplorerRestart' }
    if ($KeepSearchIndexing)  { $argList += '-KeepSearchIndexing' }
    try { Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList -Wait }
    catch {
        Write-Host ''
        Write-Host 'Administrator rights are required.' -ForegroundColor Red
        Write-Host 'Right-click GamingPC-Setup.ps1 and choose "Run with PowerShell" again.' -ForegroundColor Yellow
        Read-Host 'Press Enter to close'
    }
    exit
}

# ---------------- logging / helpers ----------------
$LogPath = Join-Path $env:SystemDrive 'GamingPC-Setup.log'
$script:OK = 0; $script:FAIL = 0; $script:WARN = 0

try { Add-Content -Path $LogPath -Value (("`r`n" + ('=' * 72) + "`r`nRUN " + (Get-Date -Format 'dd-MM-yyyy HH:mm:ss'))) -Encoding UTF8 } catch {}

function Write-Log {
    param([string]$Msg, [ValidateSet('OK','FAIL','WARN','INFO')][string]$Level = 'INFO')
    $line = '[{0}] [{1}] {2}' -f (Get-Date -Format 'HH:mm:ss'), $Level, $Msg
    switch ($Level) {
        'OK'   { $script:OK++ }
        'FAIL' { $script:FAIL++ }
        'WARN' { $script:WARN++ }
    }
    if ($Level -eq 'FAIL')      { Write-Host $line -ForegroundColor Red }
    elseif ($Level -eq 'WARN')  { Write-Host $line -ForegroundColor Yellow }
    else                        { Write-Host $line }
    try { Add-Content -Path $LogPath -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue } catch {}
}

function Section {
    param([string]$Title)
    Write-Host ''
    Write-Host ('========== ' + $Title + ' ==========') -ForegroundColor Cyan
    try { Add-Content -Path $LogPath -Value ("`r`n========== " + $Title + " ==========") -Encoding UTF8 } catch {}
}

function Invoke-Step {
    param([string]$Name, [scriptblock]$Action, [switch]$WarnOnly)
    try {
        & $Action
        Write-Log -Msg $Name -Level OK
    }
    catch {
        if ($WarnOnly) { Write-Log -Msg ($Name + ' -> ' + $_.Exception.Message) -Level WARN }
        else           { Write-Log -Msg ($Name + ' -> ' + $_.Exception.Message) -Level FAIL }
    }
}

function Set-Reg {
    param([string]$Path, [string]$Name, $Value, [string]$Type = 'DWord')
    if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force | Out-Null }
    New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Type -Force | Out-Null
}

function Add-PendingDelete {
    param([string]$FullPath)
    $key = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager'
    $cur = @((Get-ItemProperty -Path $key -Name 'PendingFileRenameOperations' -ErrorAction SilentlyContinue).PendingFileRenameOperations)
    $src = '\??\' + $FullPath
    if ($cur -contains $src) { return }
    $list = New-Object System.Collections.Generic.List[string]
    foreach ($x in $cur) { if ($null -ne $x -and [string]$x -ne '') { $list.Add([string]$x) } }
    $list.Add($src)
    $list.Add('')
    Set-ItemProperty -Path $key -Name 'PendingFileRenameOperations' -Value ([string[]]$list.ToArray()) -Type MultiString
}

function Disable-Svc {
    param([string]$Name)
    $svc = Get-Service -Name $Name -ErrorAction SilentlyContinue
    if (-not $svc) { return }
    try { Stop-Service -Name $Name -Force -ErrorAction SilentlyContinue } catch {}
    $done = $false
    try { Set-Service -Name $Name -StartupType Disabled -ErrorAction Stop; $done = $true } catch {}
    if (-not $done) {
        & sc.exe config $Name start= disabled | Out-Null
        if ($LASTEXITCODE -eq 0) { $done = $true }
    }
    if (-not $done) {
        try {
            Set-ItemProperty -Path ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $Name) -Name Start -Value 4 -Type DWord -ErrorAction Stop
            $done = $true
        } catch {}
    }
    if ($done) { Write-Log -Msg ('disabled service: ' + $Name) -Level OK }
    else       { Write-Log -Msg ('could not disable service: ' + $Name) -Level WARN }
}

# ---------------- banner ----------------
Section 'Gaming PC Setup'
$osInfo = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
$buildNumber = 0
try { $buildNumber = [int]$osInfo.BuildNumber } catch {}
$isWin11 = $buildNumber -ge 22000
Write-Log -Msg ('Computer   : ' + $env:COMPUTERNAME)
Write-Log -Msg ('User       : ' + $env:USERNAME)
Write-Log -Msg ('Windows    : ' + $osInfo.Caption + '  build ' + $osInfo.BuildNumber)
Write-Log -Msg ('Detected   : ' + $(if ($isWin11) { 'Windows 11' } else { 'Windows 10' }) + ' profile')
$ipList = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
    Select-Object -ExpandProperty IPAddress) -join ', '
Write-Log -Msg ('LAN IP     : ' + $ipList)
Write-Log -Msg ('Share path : \\' + $env:COMPUTERNAME + '\Share   (open sharing is opt-in)')

# ============================================================
# 1) LAN SHARING
# ============================================================
Section '1/9  LAN sharing'

# Open sharing = Everyone access to \\<PC>\Share + blank-password network logon
# + guest-share client. Risks on a shared/untrusted network, so it is opt-in.
$openShare = $false
if ($AllowOpenShare) {
    $openShare = $true
    Write-Log -Msg 'Open LAN sharing enabled with -AllowOpenShare' -Level WARN
}
else {
    Write-Log -Msg 'Open LAN sharing is OFF by default (Everyone share, blank-password logon, guest-share client).' -Level WARN
    $answer = ''
    try { $answer = Read-Host 'Enable the open \\<THIS-PC>\Share for Everyone and blank-password network logon? Type YES to enable' } catch { }
    if ($answer -eq 'YES') {
        $openShare = $true
        Write-Log -Msg 'Open LAN sharing enabled at the prompt' -Level WARN
    }
    else {
        Write-Log -Msg 'Open LAN sharing skipped - other PCs can still use shares you already have.'
    }
}
if ($openShare) { Write-Log -Msg ('Open share: \\' + $env:COMPUTERNAME + '\Share  (Everyone: modify)') -Level WARN }

Invoke-Step 'Network profile -> Private' {
    $changed = $false
    Get-NetConnectionProfile -ErrorAction Stop | ForEach-Object {
        if ($_.NetworkCategory -ne 'Private') {
            Set-NetConnectionProfile -InterfaceIndex $_.InterfaceIndex -NetworkCategory Private -ErrorAction Stop
            $changed = $true
        }
    }
    if (-not $changed) { Write-Log -Msg 'already Private' }
}

Invoke-Step 'Firewall groups (Network Discovery / File and Printer Sharing)' {
    foreach ($g in @('Network Discovery','File and Printer Sharing')) {
        $out = & netsh advfirewall firewall set rule group="$g" new enable=Yes 2>&1
        if ($LASTEXITCODE -ne 0) { throw ($g + ': ' + ($out -join ' ')) }
    }
} -WarnOnly

Invoke-Step 'Firewall rules for LAN (SMB + discovery, LocalSubnet only)' {
    $defs = @(
        @{ N = 'GamingPC LAN - SMB 445';            P = 'TCP'; Port = 445  },
        @{ N = 'GamingPC LAN - NetBIOS 139';        P = 'TCP'; Port = 139  },
        @{ N = 'GamingPC LAN - NetBIOS 137';        P = 'UDP'; Port = 137  },
        @{ N = 'GamingPC LAN - NetBIOS 138';        P = 'UDP'; Port = 138  },
        @{ N = 'GamingPC LAN - WSD 5357';           P = 'TCP'; Port = 5357 },
        @{ N = 'GamingPC LAN - WS-Discovery 3702';  P = 'UDP'; Port = 3702 },
        @{ N = 'GamingPC LAN - LLMNR 5355';         P = 'UDP'; Port = 5355 }
    )
    foreach ($d in $defs) {
        if (Get-NetFirewallRule -DisplayName $d.N -ErrorAction SilentlyContinue) {
            Set-NetFirewallRule -DisplayName $d.N -Enabled True -Profile Private -Action Allow -RemoteAddress LocalSubnet -ErrorAction Stop
        }
        else {
            New-NetFirewallRule -DisplayName $d.N -Group 'GamingPC LAN' -Direction Inbound -Protocol $d.P -LocalPort $d.Port -Action Allow -Profile Private -RemoteAddress LocalSubnet -ErrorAction Stop | Out-Null
        }
    }
}

Invoke-Step 'Discovery / sharing services on Automatic' {
    foreach ($n in @('FDResPub','fdPHost','SSDPSRV','upnphost','LanmanServer','LanmanWorkstation')) {
        $s = Get-Service -Name $n -ErrorAction SilentlyContinue
        if (-not $s) { continue }
        Set-Service -Name $n -StartupType Automatic -ErrorAction Stop
        if ($s.Status -ne 'Running') { Start-Service -Name $n -ErrorAction SilentlyContinue }
    }
}

if ($openShare) {
    Invoke-Step 'Blank-password network logon allowed' {
        Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' 'LimitBlankPasswordUse' 0
    }

    Invoke-Step 'Client can open guest shares on other PCs' {
        Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters' 'AllowInsecureGuestAuth' 1
    }
}
else {
    Write-Log -Msg 'Blank-password logon + guest-share client left at Windows defaults (open sharing off)' -Level WARN
}

Invoke-Step 'SMB2 on / SMB1 off' {
    Set-SmbServerConfiguration -EnableSMB1Protocol $false -EnableSMB2Protocol $true -Force -ErrorAction Stop
}

if ($openShare) {
    Invoke-Step 'Shared folder C:\Share' {
        $sharePath = 'C:\Share'
        if (-not (Test-Path -LiteralPath $sharePath)) { New-Item -Path $sharePath -ItemType Directory -Force | Out-Null }
        & icacls.exe $sharePath /grant '*S-1-1-0:(OI)(CI)M' /C | Out-Null
        if (-not (Get-SmbShare -Name 'Share' -ErrorAction SilentlyContinue)) {
            $everyone = (New-Object System.Security.Principal.SecurityIdentifier('S-1-1-0')).Translate([System.Security.Principal.NTAccount]).Value
            New-SmbShare -Name 'Share' -Path $sharePath -FullAccess $everyone -ErrorAction Stop | Out-Null
        }
    }
}
else {
    Write-Log -Msg 'Open Everyone share C:\Share not created (open sharing off)' -Level WARN
}

# ============================================================
# 2) DATE / TIME / NUMLOCK
# ============================================================
Section '2/9  Date, time, time zone, NumLock'

Invoke-Step 'Time zone -> India Standard Time (UTC +5:30)' {
    Set-TimeZone -Id 'India Standard Time' -ErrorAction Stop
}

Invoke-Step '12-hour clock with AM/PM, dd-MM-yyyy' {
    $intl = 'HKCU:\Control Panel\International'
    Set-Reg $intl 'sShortTime'  'h:mm tt'      String
    Set-Reg $intl 'sTimeFormat' 'h:mm:ss tt'   String
    Set-Reg $intl 'sShortDate'  'dd-MM-yyyy'   String
    Set-Reg $intl 'sLongDate'   'dd MMMM yyyy' String
    Set-Reg $intl 'iTime'       0
}

Invoke-Step 'NumLock ON at lock screen and after login' {
    # 2 = NumLock on; .DEFAULT is used by the logon/lock screen before any user logs in
    Set-Reg 'HKCU:\Control Panel\Keyboard' 'InitialKeyboardIndicators' '2' String
    Set-Reg 'Registry::HKEY_USERS\.DEFAULT\Control Panel\Keyboard' 'InitialKeyboardIndicators' '2' String
}

Invoke-Step 'Windows Time service + NTP sync' {
    Set-Service -Name w32time -StartupType Automatic -ErrorAction Stop
    Start-Service -Name w32time -ErrorAction SilentlyContinue
    & w32tm /config /manualpeerlist:'time.windows.com,0x8' /syncfromflags:manual /update | Out-Null
    Restart-Service -Name w32time -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1
    & w32tm /resync /force | Out-Null
} -WarnOnly

# ============================================================
# 3) POWER - NEVER SLEEP
# ============================================================
Section '3/9  Power (never sleep)'

Invoke-Step 'High performance power plan' {
    & powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>$null
    if ($LASTEXITCODE -ne 0) { throw 'High performance plan not available' }
}

Invoke-Step 'Never sleep / never hibernate / disks never off / screen never off' {
    & powercfg /change standby-timeout-ac 0
    & powercfg /change hibernate-timeout-ac 0
    & powercfg /change disk-timeout-ac 0
    & powercfg /change monitor-timeout-ac 0
    & powercfg /hibernate off 2>$null
}

Invoke-Step 'USB selective suspend off + PCIe power saving off' {
    & powercfg /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0
    & powercfg /setacvalueindex SCHEME_CURRENT 501a4d13-42af-4429-9fd1-a8218c268e20 ee12f906-d277-404b-b6da-e5fa1a576df5 0
    & powercfg /setactive SCHEME_CURRENT
}

# ============================================================
# 4) ICONS + LOGON ICON CACHE TASK
# ============================================================
Section '4/9  Icon cache'

Invoke-Step 'Icon cache limit + Fast Startup off' {
    Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' 'Max Cached Icons' '4096' String
    Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 0
    Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' 'AutoRestartShell' 1
}

if (-not $SkipExplorerRestart) {
    Invoke-Step 'Rebuild icon + thumbnail cache now' {
        $dir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Explorer'
        Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
        # del handles memory-mapped cache files instantly; Remove-Item can stall on them
        & cmd.exe /c ('del /f /q "' + $dir + '\iconcache*.db" "' + $dir + '\thumbcache*.db" >nul 2>&1')
        & cmd.exe /c ('del /f /q "' + (Join-Path $env:LOCALAPPDATA 'IconCache.db') + '" >nul 2>&1')
        $left = @(Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like 'iconcache*' -or $_.Name -like 'thumbcache*' })
        foreach ($f in $left) { Add-PendingDelete $f.FullName }
        Write-Log -Msg ('cache files cleared now, leftover queued for next boot: ' + $left.Count)
        Start-Sleep -Seconds 4
        if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
    } -WarnOnly
}

Invoke-Step 'Scheduled task: rebuild icon cache at every boot/logon (highest priority)' {
    $appDir = 'C:\ProgramData\GamingPC'
    if (-not (Test-Path -LiteralPath $appDir)) { New-Item -Path $appDir -ItemType Directory -Force | Out-Null }
    $cleanup = Join-Path $appDir 'IconCacheCleanup.ps1'
    $code = @'
$ErrorActionPreference = 'SilentlyContinue'

# Run once per boot: the boot trigger clears the cache before Explorer loads,
# the logon trigger then skips because this boot was already cleaned.
$marker = 'C:\ProgramData\GamingPC\IconCache.last'
$boot = $null
try { $boot = (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime } catch {}
if ($boot) {
    $last = ''
    try { $last = (Get-Content -LiteralPath $marker -TotalCount 1 -ErrorAction Stop) } catch {}
    if ($last -eq $boot.ToString('o')) { exit 0 }
}

# Delete icon + thumbnail cache for every local profile (no Explorer is running at boot)
$skip = @('Public','Default','Default User','All Users')
$cleaned = 0
Get-ChildItem 'C:\Users' -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $skip -notcontains $_.Name } | ForEach-Object {
    $cleaned++
    $dir = Join-Path $_.FullName 'AppData\Local\Microsoft\Windows\Explorer'
    if (Test-Path -LiteralPath $dir) {
        & cmd.exe /c ('del /f /q "' + $dir + '\iconcache*.db" "' + $dir + '\thumbcache*.db" >nul 2>&1')
    }
    $old = Join-Path $_.FullName 'AppData\Local\IconCache.db'
    if (Test-Path -LiteralPath $old) { & cmd.exe /c ('del /f /q "' + $old + '" >nul 2>&1') }
}

$log = 'C:\ProgramData\GamingPC\IconCache.log'
try {
    Add-Content -LiteralPath $log -Value ((Get-Date -Format 'dd-MM-yyyy HH:mm:ss') + '  cleaned profiles=' + $cleaned) -Encoding UTF8 -ErrorAction SilentlyContinue
} catch {}

if ($boot) { Set-Content -LiteralPath $marker -Value $boot.ToString('o') -Force }
else       { Set-Content -LiteralPath $marker -Value (Get-Date -Format 'o') -Force }
'@
    Set-Content -Path $cleanup -Value $code -Encoding ASCII -Force

    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $cleanup + '"')
    $tStart = New-ScheduledTaskTrigger -AtStartup
    $tStart.Delay = 'PT5S'
    $tLogon = New-ScheduledTaskTrigger -AtLogOn
    $tLogon.Delay = 'PT10S'
    $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -Priority 0 -Hidden
    $sec = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    Register-ScheduledTask -TaskName 'GamingPC - Rebuild Icon Cache' -Action $action -Trigger @($tStart,$tLogon) -Settings $set -Principal $sec -Description 'Clears icon/thumbnail cache once per boot, before Explorer loads, so white icons cannot come back.' -Force | Out-Null
}

# ============================================================
# 5) UNUSED SERVICES + WINDOWS SEARCH
# ============================================================
Section '5/9  Unused services + Windows Search'

$svcOff = @('DiagTrack','dmwappushservice','MapsBroker','RetailDemo','lfsvc','wisvc','RemoteRegistry','Fax')
foreach ($s in $svcOff) { Disable-Svc $s }

Invoke-Step 'SysMain (Superfetch): off only when every disk is an SSD' {
    $disks = @()
    try { $disks = @(Get-PhysicalDisk -ErrorAction Stop) } catch {}
    $hdd = @($disks | Where-Object { $_.MediaType -eq 'HDD' })
    if ($disks.Count -gt 0 -and $hdd.Count -eq 0) {
        Disable-Svc 'SysMain'
    }
    else {
        Write-Log -Msg ('SysMain kept: ' + $(if ($disks.Count -eq 0) { 'disk type unknown' } else { $hdd.Count.ToString() + ' HDD present' }))
    }
} -WarnOnly

Invoke-Step 'Error reporting -> Manual' {
    $w = Get-Service -Name WerSvc -ErrorAction SilentlyContinue
    if ($w) { Set-Service -Name WerSvc -StartupType Manual -ErrorAction Stop }
}

Invoke-Step 'Print Spooler: off only when no printer is installed' {
    $printers = @()
    if (Get-Command Get-Printer -ErrorAction SilentlyContinue) { $printers = @(Get-Printer -ErrorAction SilentlyContinue) }
    if ($printers.Count -eq 0) { Disable-Svc 'Spooler' }
    else { Write-Log -Msg ('Spooler kept: ' + $printers.Count + ' printer(s) installed') }
}

if ($KeepSearchIndexing) {
    Invoke-Step 'Windows Search kept Automatic (-KeepSearchIndexing)' {
        Set-Service -Name WSearch -StartupType Automatic -ErrorAction Stop
        Start-Service -Name WSearch -ErrorAction SilentlyContinue
    }
    Write-Log -Msg 'Search indexing left on by request' -Level WARN
}
else {
    Invoke-Step 'Windows Search -> on demand (less RAM, no background indexing)' {
        $w = Get-Service -Name WSearch -ErrorAction SilentlyContinue
        if (-not $w) { Write-Log -Msg 'WSearch not present'; return }
        Stop-Service -Name WSearch -Force -ErrorAction SilentlyContinue
        Set-Service -Name WSearch -StartupType Manual -ErrorAction Stop
        Write-Log -Msg 'WSearch = Manual (on-demand; no background indexing)'
    }
    Invoke-Step 'Windows Search: no web/Bing results, no Cortana' {
        $ws = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'
        Set-Reg $ws 'DisableWebSearch' 1
        Set-Reg $ws 'ConnectedSearchUseWeb' 0
        Set-Reg $ws 'AllowCortana' 0
        Set-Reg $ws 'AllowSearchToUseLocation' 0
    } -WarnOnly
}

Invoke-Step 'Search indexer processes -> Idle CPU priority (IFEO)' {
    foreach ($exe in @('SearchIndexer.exe','SearchProtocolHost.exe','SearchFilterHost.exe')) {
        $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\' + $exe + '\PerfOptions'
        Set-Reg $k 'CpuPriorityClass' 1   # 1 = Idle
        Set-Reg $k 'IoPriority' 1         # 1 = Low
        Set-Reg $k 'PagePriority' 1
    }
}

# ============================================================
# 6) DEFENDER
# ============================================================
Section '6/9  Windows Defender for gaming'

$defenderActive = $false
try { $defenderActive = [bool](Get-MpComputerStatus).AntivirusEnabled } catch {}
if (-not $defenderActive) {
    Write-Log -Msg 'Defender is not the active antivirus - skipping Defender tuning' -Level WARN
}
else {
    Invoke-Step 'Exclude game folders' {
        $candidates = New-Object System.Collections.Generic.List[string]
        foreach ($p in @(
            'D:\Grand Theft Auto V',
            'C:\Program Files (x86)\Steam\steamapps\common',
            'C:\Program Files\Steam\steamapps\common',
            'C:\Program Files (x86)\Epic Games',
            'C:\Program Files\Epic Games',
            'C:\Program Files\Riot Games',
            'C:\Riot Games'
        )) { $candidates.Add($p) }

        $systemDriveLetter = $env:SystemDrive.TrimEnd(':')
        foreach ($drv in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^[A-Za-z]$' -and $_.Name -ne $systemDriveLetter })) {
            # gaming PC: whole non-system drive is a game drive
            $candidates.Add(($drv.Name + ':\'))
            foreach ($sub in @('Games','SteamLibrary','Steam','Epic Games','Riot Games','Battle.net')) {
                $candidates.Add(($drv.Name + ':\' + $sub))
            }
        }

        $existing = @($candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -Unique)
        if ($existing.Count -eq 0) { throw 'no game folder found to exclude' }
        Add-MpPreference -ExclusionPath $existing -ErrorAction Stop
        Write-Log -Msg ('excluded paths: ' + $existing.Count)
        foreach ($e in $existing) { Write-Log -Msg ('  + ' + $e) }
    }

    Invoke-Step 'Defender CPU 5% + low CPU priority + quick scan daily 03:00' {
        Set-MpPreference -ScanAvgCPULoadFactor 5 -ErrorAction Stop
        Set-MpPreference -EnableLowCpuPriority $true -ErrorAction SilentlyContinue
        Set-MpPreference -ScanScheduleDay 0 -ScanScheduleTime 03:00 -ScanParameters QuickScan -ErrorAction Stop
        Set-MpPreference -CheckForSignaturesBeforeRunningScan $false -ErrorAction SilentlyContinue
        Set-MpPreference -DisableCatchupQuickScan $true -DisableCatchupFullScan $true -ErrorAction SilentlyContinue
    }

    Invoke-Step 'Defender updates once a day (04:30) + no network-file scanning' {
        Set-MpPreference -SignatureUpdateInterval 24 -ErrorAction Stop
        Set-MpPreference -SignatureScheduleDay 0 -SignatureScheduleTime 04:30 -ErrorAction SilentlyContinue
        Set-MpPreference -DisableScanningNetworkFiles $true -ErrorAction SilentlyContinue
        Set-MpPreference -DisableScanningMappedNetworkDrivesForFullScan $true -ErrorAction SilentlyContinue
    }

    Invoke-Step 'Defender maintenance tasks -> low priority' {
        $dtasks = @(Get-ScheduledTask -TaskPath '\Microsoft\Windows\Windows Defender\' -ErrorAction SilentlyContinue)
        if ($dtasks.Count -eq 0) { throw 'no Defender tasks found' }
        foreach ($t in $dtasks) {
            $st = $t.Settings
            $st.Priority = 9
            Set-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -Settings $st -ErrorAction Stop | Out-Null
        }
    } -WarnOnly

    try {
        $mp = Get-Process MsMpEng -ErrorAction Stop
        $mp.PriorityClass = 'Idle'
        Write-Log -Msg 'MsMpEng.exe priority -> Idle' -Level OK
    } catch {
        Write-Log -Msg 'MsMpEng.exe priority is locked by Windows (protected process). Using 5% CPU cap + EnableLowCpuPriority + low-priority tasks instead.' -Level WARN
    }
}

# ============================================================
# 7) STARTUP APPS / BROWSERS / UPDATERS
# ============================================================
Section '7/9  Startup, browsers and updaters'

Invoke-Step 'Edge: startup boost + background mode off' {
    $e = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'
    Set-Reg $e 'StartupBoostEnabled' 0
    Set-Reg $e 'BackgroundModeEnabled' 0
}

Invoke-Step 'Chrome: background mode off (fully closes when closed)' {
    Set-Reg 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'BackgroundModeEnabled' 0
}

Invoke-Step 'Java updater off (32-bit and 64-bit)' {
    foreach ($j in @('HKLM:\SOFTWARE\JavaSoft\Java Update\Policy','HKLM:\SOFTWARE\WOW6432Node\JavaSoft\Java Update\Policy')) {
        Set-Reg $j 'EnableJavaUpdate' 0
        Set-Reg $j 'EnableAutoUpdateCheck' 0
    }
}

Invoke-Step 'Updater services off (Edge / Chrome / Java)' {
    $names = @(Get-Service -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -match '^(edgeupdate|edgeupdatem|MicrosoftEdgeElevationService|gupdate|gupdatem|GoogleChromeElevationService|GoogleUpdater.*|JavaQuickStarterService)$'
    } | Select-Object -ExpandProperty Name)
    if ($names.Count -eq 0) { Write-Log -Msg 'no updater services installed'; return }
    foreach ($n in $names) { Disable-Svc $n }
}

Invoke-Step 'Browser/Java update tasks disabled' {
    $n = 0
    Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -match 'EdgeUpdate|GoogleUpdate|GoogleUpdater|Java' } | ForEach-Object {
        try { Disable-ScheduledTask -TaskPath $_.TaskPath -TaskName $_.TaskName -ErrorAction Stop | Out-Null; $n++ } catch {}
    }
    Write-Log -Msg ('update tasks disabled: ' + $n)
} -WarnOnly

Invoke-Step 'Remove Edge/Chrome/Java auto-start entries' {
    $keys = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'
    )
    $pattern = 'MicrosoftEdgeAutoLaunch|GoogleChromeAutoLaunch|SunJavaUpdateSched|jusched|JavaUpdate|GoogleUpdate|GoogleUpdater|EdgeAutoLaunch'
    foreach ($k in $keys) {
        if (-not (Test-Path -LiteralPath $k)) { continue }
        $props = Get-ItemProperty -Path $k -ErrorAction SilentlyContinue
        foreach ($p in @($props.PSObject.Properties)) {
            if ($p.Name -like 'PS*') { continue }
            if ($p.Name -match $pattern) {
                Remove-ItemProperty -Path $k -Name $p.Name -Force -ErrorAction SilentlyContinue
                Write-Log -Msg ('removed startup entry: ' + $p.Name)
            }
        }
    }
    foreach ($p in @('MicrosoftEdgeUpdate','edgeupdate','GoogleUpdate','GoogleUpdater','jusched')) {
        Stop-Process -Name $p -Force -ErrorAction SilentlyContinue
    }
} -WarnOnly

# ============================================================
# 8) GAMING TWEAKS
# ============================================================
Section '8/9  Gaming tweaks'

Invoke-Step 'Game Mode on / GameDVR off' {
    Set-Reg 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 1
    Set-Reg 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1
    Set-Reg 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0
    Set-Reg 'HKCU:\System\GameConfigStore' 'GameDVR_FSEBehaviorMode' 2
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'HistoricalCaptureEnabled' 0
}

Invoke-Step 'Multimedia profile: no network throttling, games get priority' {
    $mm = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
    Set-Reg $mm 'NetworkThrottlingIndex' 0xFFFFFFFF
    Set-Reg $mm 'SystemResponsiveness' 0
    $games = $mm + '\Tasks\Games'
    Set-Reg $games 'Affinity' 0
    Set-Reg $games 'Background Only' 'False' String
    Set-Reg $games 'Clock Rate' 10000
    Set-Reg $games 'GPU Priority' 8
    Set-Reg $games 'Priority' 6
    Set-Reg $games 'Scheduling Category' 'High' String
    Set-Reg $games 'SFIO Priority' 'High' String
}

Invoke-Step 'Power throttling off (foreground apps get full CPU)' {
    Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff' 1
}

Invoke-Step 'Nagle algorithm off on active network adapters' {
    $adapters = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })
    if ($adapters.Count -eq 0) { throw 'no active physical adapter' }
    foreach ($a in $adapters) {
        $key = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\' + $a.InterfaceGuid
        if (-not (Test-Path -LiteralPath $key)) { continue }
        Set-Reg $key 'TcpAckFrequency' 1
        Set-Reg $key 'TCPNoDelay' 1
        Set-Reg $key 'TcpDelAckTicks' 0
    }
}

Invoke-Step 'Telemetry services off' {
    foreach ($n in @('DiagTrack','dmwappushservice')) { Disable-Svc $n }
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 0
}

Invoke-Step 'Store auto-update off, no consumer suggestions' {
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore' 'AutoDownload' 2
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' 1
}

if ($isWin11) {
    Invoke-Step 'Windows 11: widgets / Copilot / recommendations off' {
        Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 0
        Set-Reg 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowCopilotButton' 0
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_IrisRecommendations' 0
        Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Chat' 'ChatIcon' 2
        # Win11 24H2/25H2/26H2 AI features (Recall, Click to Do)
        Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1
        Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableClickToDo' 1
    } -WarnOnly
    Write-Log -Msg 'Windows 11 specific tweaks applied'
}

# ============================================================
# 9) WINDOWS UPDATE OFF
# ============================================================
Section '9/9  Windows Update off'

if ($SkipUpdateDisable) {
    Write-Log -Msg 'Windows Update left untouched (-SkipUpdateDisable)' -Level WARN
}
else {
    foreach ($svc in @('wuauserv','UsoSvc','WaaSMedicSvc','DoSvc')) { Disable-Svc $svc }

    Invoke-Step 'Windows Update policy (no auto update, no WU drivers)' {
        $au = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
        Set-Reg $au 'NoAutoUpdate' 1
        Set-Reg $au 'AUOptions' 1
        Set-Reg $au 'NoAutoRebootWithLoggedOnUsers' 1
        $wu = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
        Set-Reg $wu 'DoNotConnectToWindowsUpdateInternetLocations' 1
        Set-Reg $wu 'ExcludeWUDriversInQualityUpdate' 1
        Set-Reg $wu 'SetDisableUXWUAccess' 1
        Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching' 'SearchOrderConfig' 0
        # Windows 11: "get the latest updates as soon as they are available" off
        Set-Reg 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' 'IsContinuousInnovationOptedIn' 0
    }

    Invoke-Step 'Windows Update scheduled tasks disabled' {
        $prefixes = @('\Microsoft\Windows\UpdateOrchestrator\','\Microsoft\Windows\WindowsUpdate\','\Microsoft\Windows\InstallService\','\Microsoft\Windows\WaaSMedic\')
        $count = 0
        Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object {
            $p = $_.TaskPath
            ($prefixes | Where-Object { $p -like ($_ + '*') }).Count -gt 0
        } | ForEach-Object {
            try { Disable-ScheduledTask -TaskPath $_.TaskPath -TaskName $_.TaskName -ErrorAction Stop | Out-Null; $count++ } catch {}
        }
        Write-Log -Msg ('tasks disabled: ' + $count)
        if ($count -eq 0) { throw 'no update tasks found or all protected' }
    } -WarnOnly

    Write-Log -Msg 'Defender signature updates still work (Defender uses its own update channel).'
}

# ---------------- summary ----------------
Section 'Summary'
Write-Log -Msg ('OK: ' + $script:OK + '   WARN: ' + $script:WARN + '   FAIL: ' + $script:FAIL)
Write-Log -Msg ('Log: ' + $LogPath)
if ($openShare) { Write-Log -Msg ('Share: \\' + $env:COMPUTERNAME + '\Share   (user: ' + $env:USERNAME + ', blank password)') }
else { Write-Log -Msg 'Open share: not enabled (default) - existing shares still work' }
if ($script:FAIL -gt 0) { Write-Log -Msg 'Some steps failed - check the FAIL lines above.' -Level WARN }
Write-Log -Msg 'Reboot once to finish (icon cache wipe, NumLock, Fast Startup off).'

Write-Host ''
Write-Host 'Setup finished.' -ForegroundColor Green
if ($openShare) { Write-Host ('  Share  : \\' + $env:COMPUTERNAME + '\Share') -ForegroundColor Cyan }
else { Write-Host '  Share  : open share not enabled (restart and answer YES to create it)' -ForegroundColor Cyan }
Write-Host ('  Log    : ' + $LogPath) -ForegroundColor Cyan
Write-Host '  Reboot recommended.' -ForegroundColor Yellow
if ($script:FAIL -eq 0) { exit 0 } else { exit 1 }
