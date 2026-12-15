#Requires -Version 5.1
<#
    Verify-GamingPC.ps1 - checks every setting applied by GamingPC-Setup.ps1
    Works on Windows 10 and Windows 11 (24H2 / 25H2 / 26H2).
    Prints PASS/FAIL per item. Exit code = number of failed checks.
    Log: C:\GamingPC-Verify.log
#>
[CmdletBinding()]
param(
    [switch]$AllowOpenShare
)

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File', ('"' + $PSCommandPath + '"')) -Wait }
    catch { Write-Host 'Admin rights required.' -ForegroundColor Red; Read-Host 'Enter to close' }
    exit
}

$LogPath = Join-Path $env:SystemDrive 'GamingPC-Verify.log'
$results = New-Object System.Collections.Generic.List[object]
$buildNumber = 0
try { $buildNumber = [int](Get-CimInstance Win32_OperatingSystem).BuildNumber } catch {}
$isWin11 = $buildNumber -ge 22000

function Check {
    param([string]$Name, [scriptblock]$Test, [string]$Detail = '')
    $ok = $false
    try { $ok = [bool](& $Test) } catch { $ok = $false; if (-not $Detail) { $Detail = $_.Exception.Message } }
    $results.Add([pscustomobject]@{
        Result = $(if ($ok) { 'PASS' } else { 'FAIL' })
        Check  = $Name
        Detail = $Detail
    })
}

function Get-RegValue {
    param([string]$Path, [string]$Name)
    try { return (Get-ItemProperty -Path $Path -Name $Name -ErrorAction Stop).$Name } catch { return $null }
}

function Get-PowerAcIndex {
    param([string]$Sub, [string]$Id)
    $out = (& powercfg /query SCHEME_CURRENT $Sub $Id 2>$null) -join "`n"
    $m = [regex]::Match($out, 'Current AC Power Setting Index:\s*0x([0-9A-Fa-f]+)')
    if ($m.Success) { return [Convert]::ToInt32($m.Groups[1].Value, 16) }
    return $null
}

function Test-NumLockValue {
    param($Value)
    if ($null -eq $Value) { return $false }
    $n = 0
    if (-not [int64]::TryParse([string]$Value, [ref]$n)) { return $false }
    return (($n -band 2) -eq 2)
}

# ---- network ----
$profiles = @(Get-NetConnectionProfile -ErrorAction SilentlyContinue)
Check 'Network profile is Private' { $profiles.Count -ge 1 -and @($profiles | Where-Object { $_.NetworkCategory -ne 'Private' }).Count -eq 0 } (($profiles | ForEach-Object { $_.Name + '=' + $_.NetworkCategory }) -join ', ')

$svc = Get-Service FDResPub,fdPHost,SSDPSRV,upnphost -ErrorAction SilentlyContinue
Check 'Discovery services running' { @($svc | Where-Object { $_.Status -ne 'Running' }).Count -eq 0 } (($svc | ForEach-Object { $_.Name + '=' + $_.Status }) -join ', ')

$shareExists = [bool](Get-SmbShare -Name 'Share' -ErrorAction SilentlyContinue)
if ($AllowOpenShare) {
    # Open sharing was requested: verify it is actually in place
    Check 'Blank-password network logon allowed' { (Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' 'LimitBlankPasswordUse') -eq 0 } ([string](Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' 'LimitBlankPasswordUse'))
    Check 'Guest-share client enabled' { (Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters' 'AllowInsecureGuestAuth') -eq 1 }
    Check 'Share "Share" exists' { [bool](Get-SmbShare -Name 'Share' -ErrorAction SilentlyContinue) } ((Get-SmbShare -Name 'Share' -ErrorAction SilentlyContinue).Path)
    Check 'Share reachable locally' { Test-Path '\\localhost\Share' }
}
else {
    # Default safe state: the open Everyone share and blank-password logon are off
    Check 'Open share not enabled (safe default)' { -not $shareExists }
    Check 'Blank-password network logon left at Windows default' { (Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' 'LimitBlankPasswordUse') -ne 0 } ([string](Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' 'LimitBlankPasswordUse'))
    Check 'Guest-share client left off' { (Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters' 'AllowInsecureGuestAuth') -ne 1 }
}
Check 'SMB2 enabled' { [bool](Get-SmbServerConfiguration).EnableSMB2Protocol }

$rule = Get-NetFirewallRule -DisplayName 'GamingPC LAN - SMB 445' -ErrorAction SilentlyContinue
Check 'Firewall rule for SMB 445' { $rule -and $rule.Enabled -eq 'True' } ([string]$rule.Enabled)

# ---- time / NumLock ----
Check 'Time zone = India Standard Time' { (Get-TimeZone).Id -eq 'India Standard Time' } (Get-TimeZone).Id
Check 'Clock format AM/PM' { (Get-RegValue 'HKCU:\Control Panel\International' 'sShortTime') -eq 'h:mm tt' } (Get-RegValue 'HKCU:\Control Panel\International' 'sShortTime')
$numLogon = Get-RegValue 'Registry::HKEY_USERS\.DEFAULT\Control Panel\Keyboard' 'InitialKeyboardIndicators'
$numUser  = Get-RegValue 'HKCU:\Control Panel\Keyboard' 'InitialKeyboardIndicators'
Check 'NumLock ON at logon screen' { Test-NumLockValue $numLogon } ([string]$numLogon)
Check 'NumLock ON after login' { Test-NumLockValue $numUser } ([string]$numUser)

# ---- power ----
$scheme = (& powercfg /getactivescheme 2>$null) -join ''
Check 'High performance plan active' { $scheme -match '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' } $scheme
$standby = Get-PowerAcIndex '238c9fa8-0aad-41ed-83f4-97be242c8f20' '29f6c1db-86da-48c5-9fdb-f2b67b1f44da'
Check 'Sleep = never (AC)' { $standby -eq 0 } ([string]$standby)
$video = Get-PowerAcIndex '7516b95f-f776-4464-8c53-06167f40cc99' '3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e'
Check 'Screen = never off (AC)' { $video -eq 0 } ([string]$video)
$hibFile = Get-Item 'C:\hiberfil.sys' -Force -ErrorAction SilentlyContinue
Check 'Hibernation disabled' { -not $hibFile } $(if ($hibFile) { 'hiberfil.sys present' } else { 'off' })

# ---- icons ----
Check 'Icon cache limit 4096' { (Get-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' 'Max Cached Icons') -eq '4096' }
$hb = Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled'
Check 'Fast Startup off' { $null -eq $hb -or $hb -eq 0 } ([string]$hb)

$iconTask = Get-ScheduledTask -TaskName 'GamingPC - Rebuild Icon Cache' -ErrorAction SilentlyContinue
Check 'Icon cache task registered' { [bool]$iconTask } ([string]$iconTask.State)
Check 'Icon cache task runs as SYSTEM' { $iconTask -and $iconTask.Principal.UserId -match 'SYSTEM' } ([string]$iconTask.Principal.UserId)
Check 'Icon cache task highest priority' { $iconTask -and $iconTask.Settings.Priority -eq 0 } ([string]$iconTask.Settings.Priority)
$iconTriggers = @($iconTask.Triggers | Where-Object { $_.CimClass.CimClassName -match 'MSFT_TaskBootTrigger|MSFT_TaskLogonTrigger' })
Check 'Icon cache task has boot + logon triggers' { $iconTriggers.Count -ge 2 } ([string]$iconTriggers.Count)
Check 'Icon cleanup script present' { Test-Path 'C:\ProgramData\GamingPC\IconCacheCleanup.ps1' }

# ---- unused services / search ----
$mustOff = @('DiagTrack','dmwappushservice','MapsBroker','RetailDemo','lfsvc','wisvc','RemoteRegistry','Fax')
$svcBad = @($mustOff | ForEach-Object { Get-Service -Name $_ -ErrorAction SilentlyContinue } | Where-Object { $_ -and $_.StartType -ne 'Disabled' })
Check 'Unused services disabled' { $svcBad.Count -eq 0 } (($svcBad | ForEach-Object { $_.Name + '=' + $_.StartType }) -join ', ')

$wsearch = Get-Service WSearch -ErrorAction SilentlyContinue
$searchIdle = Get-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\SearchIndexer.exe\PerfOptions' 'CpuPriorityClass'
Check 'Search on-demand (or idle-backed Automatic)' { $wsearch -and ($wsearch.StartType -eq 'Manual' -or ($wsearch.StartType -eq 'Automatic' -and $searchIdle -eq 1)) } ([string]$wsearch.StartType)
Check 'Search indexer starts at Idle priority' { $searchIdle -eq 1 } ([string]$searchIdle)

# ---- defender ----
$mp = $null
try { $mp = Get-MpPreference -ErrorAction Stop } catch {}
Check 'Defender CPU limit 5%' { $mp -and $mp.ScanAvgCPULoadFactor -eq 5 } ([string]$mp.ScanAvgCPULoadFactor)
Check 'Defender low CPU priority on' { $mp -and $mp.EnableLowCpuPriority -eq $true } ([string]$mp.EnableLowCpuPriority)
Check 'Defender updates once a day' { $mp -and $mp.SignatureUpdateInterval -eq 24 } ([string]$mp.SignatureUpdateInterval)
Check 'Defender skips network files' { $mp -and $mp.DisableScanningNetworkFiles -eq $true } ([string]$mp.DisableScanningNetworkFiles)
Check 'Defender game exclusions present' { $mp -and @($mp.ExclusionPath).Count -ge 1 } ([string]@($mp.ExclusionPath).Count)
$dtasks = @(Get-ScheduledTask -TaskPath '\Microsoft\Windows\Windows Defender\' -ErrorAction SilentlyContinue)
$dtPrio = $null
if ($dtasks.Count -gt 0) { $dtPrio = ($dtasks | ForEach-Object { $_.Settings.Priority } | Measure-Object -Minimum).Minimum }
Check 'Defender tasks low priority' { $null -ne $dtPrio -and $dtPrio -ge 9 } ([string]$dtPrio)

# ---- startup apps / updaters ----
Check 'Edge startup boost off' { (Get-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'StartupBoostEnabled') -eq 0 }
Check 'Edge background mode off' { (Get-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'BackgroundModeEnabled') -eq 0 }
Check 'Chrome background mode off' { (Get-RegValue 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'BackgroundModeEnabled') -eq 0 }
Check 'Java auto-update off' { (Get-RegValue 'HKLM:\SOFTWARE\JavaSoft\Java Update\Policy' 'EnableJavaUpdate') -eq 0 } ([string](Get-RegValue 'HKLM:\SOFTWARE\JavaSoft\Java Update\Policy' 'EnableJavaUpdate'))

$upSvc = @(Get-Service -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -match '^(edgeupdate|edgeupdatem|MicrosoftEdgeElevationService|gupdate|gupdatem|GoogleChromeElevationService|GoogleUpdater.*|JavaQuickStarterService)$' -and $_.StartType -ne 'Disabled'
})
Check 'Updater services disabled' { $upSvc.Count -eq 0 } (($upSvc | ForEach-Object { $_.Name + '=' + $_.StartType }) -join ', ')

$upTasks = @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object {
    $_.TaskName -match 'EdgeUpdate|GoogleUpdate|GoogleUpdater|Java' -and $_.State -ne 'Disabled'
})
Check 'Updater tasks disabled' { $upTasks.Count -eq 0 } (($upTasks | ForEach-Object { $_.TaskName + '=' + $_.State }) -join ', ')

$runKeys = @(
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'
)
$runHits = New-Object System.Collections.Generic.List[string]
foreach ($k in $runKeys) {
    $props = Get-ItemProperty -Path $k -ErrorAction SilentlyContinue
    foreach ($p in @($props.PSObject.Properties)) {
        if ($p.Name -like 'PS*') { continue }
        if ($p.Name -match 'MicrosoftEdgeAutoLaunch|GoogleChromeAutoLaunch|SunJavaUpdateSched|jusched|JavaUpdate|GoogleUpdate|GoogleUpdater|EdgeAutoLaunch') {
            $runHits.Add($p.Name)
        }
    }
}
Check 'No Edge/Chrome/Java auto-start entries' { $runHits.Count -eq 0 } (($runHits | Select-Object -Unique) -join ', ')

# ---- gaming ----
Check 'Game Mode on' { (Get-RegValue 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled') -eq 1 }
Check 'GameDVR off' { (Get-RegValue 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled') -eq 0 }
$nti = Get-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex'
Check 'Network throttling off' { $nti -eq -1 -or $nti -eq 4294967295 } ([string]$nti)
Check 'SystemResponsiveness = 0' { (Get-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness') -eq 0 }
Check 'Power throttling off' { (Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff') -eq 1 }
$diag = Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Services\DiagTrack' 'Start'
Check 'Telemetry service disabled' { $diag -eq 4 } ([string]$diag)

$nic = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })
$nagle = $null
if ($nic.Count -gt 0) { $nagle = Get-RegValue ('HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\' + $nic[0].InterfaceGuid) 'TcpAckFrequency' }
Check 'Nagle off on active NIC' { $nagle -eq 1 } ([string]$nagle)

if ($isWin11) {
    Check 'Win11: widgets/news off' { (Get-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests') -eq 0 }
    Check 'Win11: Recall / Click to Do off' { (Get-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis') -eq 1 -and (Get-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableClickToDo') -eq 1 }
}

# ---- windows update ----
$wu = Get-Service wuauserv -ErrorAction SilentlyContinue
Check 'Windows Update service disabled' { $wu.StartType -eq 'Disabled' } ([string]$wu.StartType)
Check 'Update policy NoAutoUpdate' { (Get-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoUpdate') -eq 1 }

# ---- report ----
$pass = @($results | Where-Object { $_.Result -eq 'PASS' }).Count
$fail = @($results | Where-Object { $_.Result -eq 'FAIL' }).Count

Write-Host ''
Write-Host ('Verify on ' + $env:COMPUTERNAME + '  -  PASS ' + $pass + ' / FAIL ' + $fail) -ForegroundColor Cyan
$results | Format-Table -AutoSize | Out-String -Width 170 | Write-Host

try {
    Add-Content -Path $LogPath -Value (("`r`n" + ('=' * 72) + "`r`nVERIFY " + (Get-Date -Format 'dd-MM-yyyy HH:mm:ss') + "  PASS=$pass FAIL=$fail")) -Encoding UTF8
    $results | ForEach-Object { Add-Content -Path $LogPath -Value ('{0}  {1}  {2}' -f $_.Result, $_.Check, $_.Detail) -Encoding UTF8 }
} catch {}

exit $fail
