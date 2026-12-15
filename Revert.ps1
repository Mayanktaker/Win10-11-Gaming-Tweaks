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
