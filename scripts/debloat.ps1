<#
  Generic ADB debloat runner for locked, non-rooted Android devices.
  Derived from the itel A665L / A70 playbook. No personal paths or serials.

  Actions:
    audit     - report package counts and key app presence (read only)
    snapshot  - write package-state files to -OutDir (read only)
    uninstall - pm uninstall --user 0 for each target in -Targets
    disable   - force-stop, clear, pm disable-user --user 0 for each target
    verify    - boot state, package counts, process/alarms scan (read only)

  Dry-run by default for mutating actions. -Mode apply is required to change the phone.
#>
[CmdletBinding()]
param(
  [ValidateSet('audit','snapshot','uninstall','disable','verify')]
  [string]$Action = 'audit',

  [ValidateSet('dryrun','apply')]
  [string]$Mode = 'dryrun',

  [string]$Adb = 'adb',
  [string]$Serial = '',
  [string]$Targets = '',
  [string]$OutDir = '',
  [int]$MinBattery = 30,
  [int]$BatchSize = 8,
  [int]$Batch = 1,
  [switch]$SkipPreflight
)

$ErrorActionPreference = 'Stop'
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Targets) { $Targets = Join-Path $scriptRoot '..\data\targets-safe.txt' }
if (-not $OutDir) { $OutDir = Join-Path $scriptRoot '..\state' }
$script:AdbExe = $Adb

function Invoke-Adb {
  param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Args)
  $previous = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    $raw = & $script:AdbExe @Args 2>&1
    return (($raw | ForEach-Object { $_.ToString() }) -join "`n")
  } finally { $ErrorActionPreference = $previous }
}

function Invoke-AdbNative {
  param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Args)
  $previous = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    $raw = & $script:AdbExe @Args 2>&1
    return (($raw | ForEach-Object { $_.ToString() }) -join "`n")
  } finally { $ErrorActionPreference = $previous }
}

function Get-PackageNames {
  param([string]$Switch = '')
  $args = @('shell','pm','list','packages')
  if ($Switch) { $args += $Switch }
  $raw = Invoke-AdbNative @args
  $names = @()
  foreach ($line in ($raw -split "`n")) {
    if ($line -match '^package:(\S+)') { $names += $Matches[1].Trim() }
  }
  return ,$names
}

function Add-Log {
  param([string]$Message)
  if (-not (Test-Path -LiteralPath $OutDir)) {
    New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
  }
  $file = Join-Path $OutDir ('change-{0}.txt' -f (Get-Date).ToString('yyyyMMdd'))
  $line = '{0}  {1}' -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'), $Message
  Add-Content -Path $file -Value $line -Encoding UTF8
}

function Assert-Preflight {
  if ($SkipPreflight) { Write-Host 'PREFLIGHT SKIPPED'; return }

  if (-not (Get-Command $script:AdbExe -ErrorAction SilentlyContinue)) {
    if (-not (Test-Path -LiteralPath $script:AdbExe)) {
      throw "adb not found: $script:AdbExe. Install platform-tools or pass -Adb <path>."
    }
  }

  Invoke-Adb kill-server | Out-Null
  Invoke-Adb start-server | Out-Null

  $devicesRaw = Invoke-Adb devices
  $attached = @()
  foreach ($line in ($devicesRaw -split "`n")) {
    if ($line -match '^(\S+)\s+(device|unauthorized|offline)\s*$') {
      $attached += [pscustomobject]@{ Serial = $Matches[1]; State = $Matches[2] }
    }
  }
  if ($attached.Count -eq 0) { throw "No device in 'adb devices'. Raw: $($devicesRaw.Trim())" }
  if ($attached.Count -gt 1 -and -not $Serial) {
    throw "Multiple devices found. Pass -Serial <serial>."
  }

  $target = if ($Serial) {
    $match = @($attached | Where-Object { $_.Serial -eq $Serial })
    if ($match.Count -ne 1) { throw "Expected serial $Serial not found." }
    $match[0]
  } else { $attached[0] }

  if ($target.State -ne 'device') {
    throw "Device $($target.Serial) is $($target.State). Unlock the phone and accept the ADB prompt."
  }
  $script:TargetSerial = $target.Serial

  $adbShellIdentity = Invoke-Adb -s $script:TargetSerial shell id
  if ($adbShellIdentity -notmatch 'uid=2000\(shell\)') {
    throw "Unexpected shell identity: $($adbShellIdentity.Trim())"
  }

  $battery = Invoke-Adb -s $script:TargetSerial shell dumpsys battery
  $m = [regex]::Match($battery, 'level:\s*(\d+)')
  if (-not $m.Success) { throw 'Cannot read battery level.' }
  $level = [int]$m.Groups[1].Value
  $usb = $battery -match 'USB powered:\s*true'
  $min = if ($usb) { $MinBattery } else { [Math]::Max($MinBattery, 50) }
  if ($level -lt $min) { throw "Battery $level% below $min%. Charge first." }

  Write-Host "PREFLIGHT OK  serial=$($script:TargetSerial)  battery=$level%  usb=$usb"
}

function Select-DeviceArgs {
  if ($script:TargetSerial) { return @('-s', $script:TargetSerial) }
  return @()
}

function Read-Targets {
  if (-not (Test-Path -LiteralPath $Targets)) { throw "Target file not found: $Targets" }
  $start = ($Batch - 1) * $BatchSize
  $all = @(Get-Content -LiteralPath $Targets |
    Where-Object { $_ -match '^\S+' } |
    ForEach-Object { ($_ -split "`t")[0].Trim() } |
    Select-Object -Unique)
  $slice = @($all | Select-Object -Skip $start -First $BatchSize)
  if ($slice.Count -eq 0) { throw "Batch $Batch is empty. Total targets: $($all.Count)" }
  return ,$slice
}

Assert-Preflight
$dev = Select-DeviceArgs

switch ($Action) {
  'audit' {
    $all = Get-PackageNames
    $third = Get-PackageNames '-3'
    $disabled = Get-PackageNames '-d'
    Write-Host "installed=$($all.Count)  third_party=$($third.Count)  disabled=$($disabled.Count)"
    foreach ($p in @('com.google.android.gms','com.android.vending','com.google.android.youtube','com.android.chrome','org.fdroid.fdroid')) {
      Write-Host ("{0,-38} {1}" -f $p, $(if ($all -contains $p) { 'PRESENT' } else { 'GONE' }))
    }
  }

  'snapshot' {
    if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
    Get-PackageNames | Set-Content (Join-Path $OutDir 'packages.txt') -Encoding UTF8
    Get-PackageNames '-s' | Set-Content (Join-Path $OutDir 'system.txt') -Encoding UTF8
    Get-PackageNames '-3' | Set-Content (Join-Path $OutDir 'third.txt') -Encoding UTF8
    Get-PackageNames '-d' | Set-Content (Join-Path $OutDir 'disabled.txt') -Encoding UTF8
    Write-Host "Snapshot written to $OutDir"
  }

  'uninstall' {
    $pkgs = Read-Targets
    Write-Host "BATCH $Batch  $($pkgs.Count) packages"
    $pkgs | ForEach-Object { Write-Host "  $_" }
    if ($Mode -eq 'dryrun') { Write-Host 'DRY RUN - no changes.'; break }

    foreach ($pkg in $pkgs) {
      $current = Get-PackageNames
      if ($current -notcontains $pkg) {
        Write-Host "SKIP already absent: $pkg"
        Add-Log "SKIP absent $pkg"
        continue
      }
      $out = Invoke-Adb @dev shell pm uninstall --user 0 $pkg
      if ($out -match 'Success') {
        Write-Host "REMOVED $pkg"
        Add-Log "UNINSTALLED $pkg"
      } else {
        Write-Host "FAILED $pkg -> $($out.Trim())"
        Add-Log "FAILED $pkg :: $($out.Trim())"
      }
    }
    Write-Host "Batch $Batch complete. Reboot and run -Action verify."
  }

  'disable' {
    $pkgs = Read-Targets
    Write-Host "BATCH $Batch  $($pkgs.Count) packages"
    $pkgs | ForEach-Object { Write-Host "  $_" }
    if ($Mode -eq 'dryrun') { Write-Host 'DRY RUN - no changes.'; break }

    foreach ($pkg in $pkgs) {
      $disabledNow = Get-PackageNames '-d'
      if ($disabledNow -contains $pkg) { Write-Host "SKIP already disabled: $pkg"; continue }
      $current = Get-PackageNames
      if ($current -notcontains $pkg) { Write-Host "SKIP absent: $pkg"; continue }

      Invoke-Adb @dev shell am force-stop $pkg | Out-Null
      $clear = Invoke-Adb @dev shell pm clear --user 0 $pkg
      if ($clear -notmatch 'Success') {
        Write-Host "CLEAR denied (continuing): $pkg"
        Add-Log "CLEAR denied $pkg"
      }
      Invoke-Adb @dev shell pm disable-user --user 0 $pkg | Out-Null
      $after = Get-PackageNames '-d'
      if ($after -contains $pkg) {
        Write-Host "DISABLED $pkg"
        Add-Log "DISABLED $pkg"
      } else {
        Write-Host "FAILED to disable: $pkg"
        Add-Log "FAILED disable $pkg"
      }
    }
    Write-Host "Batch $Batch complete. Reboot and run -Action verify."
  }

  'verify' {
    Write-Host "boot_completed = [$(Invoke-Adb @dev shell getprop sys.boot_completed)]"
    Write-Host "bootanim       = [$(Invoke-Adb @dev shell getprop init.svc.bootanim)]"
    $all = Get-PackageNames
    $disabled = Get-PackageNames '-d'
    Write-Host "installed=$($all.Count) disabled=$($disabled.Count)"
    $ps = Invoke-Adb @dev shell ps -A
    foreach ($c in @('gms','youtube','chrome','facebook','tranengine','hoffnung','batterylab')) {
      $n = @($ps -split "`n" | Where-Object { $_ -match $c }).Count
      Write-Host ("{0,-18} {1}" -f $c, $n)
    }
  }
}
