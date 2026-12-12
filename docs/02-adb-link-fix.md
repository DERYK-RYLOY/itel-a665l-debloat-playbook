# 02 — Fixing the ADB link on Windows

Symptom: the phone is connected, Windows shows an `ADB Interface` with no warning
icon, but `adb devices` prints an empty list — not `unauthorized`, not `offline`.
Just nothing.

## Cause

ADB on Windows enumerates devices through a fixed device-interface GUID:

```
{F72FE0D4-CBCB-407D-8814-9ED673D0DD6B}
```

Some Unisoc/Transsion phones come up with Microsoft's generic WinUSB driver bound
to the ADB interface (`USB\Class_ff&SubClass_42&Prot_01`) but without that GUID
registered. ADB queries the GUID, finds nothing, and returns an empty list silently.

A second, independent cause: another ADB server is holding the USB interface. Any
program that starts ADB on a different port (for example `adb -L tcp:5038 ...`)
creates a second server that can silently block the normal one.

## Diagnose (read only)

```powershell
# What Windows sees
Get-PnpDevice -PresentOnly |
  Where-Object { $_.InstanceId -match 'VID_1782|VID_18D1' } |
  Select-Object Status, FriendlyName, InstanceId

# Interface class of the ADB interface
Get-PnpDeviceProperty -InstanceId '<instance-id>' `
  -KeyName DEVPKEY_Device_CompatibleIds

# GUID currently registered
Get-ItemProperty `
  'HKLM:\SYSTEM\CurrentControlSet\Enum\<instance-id>\Device Parameters' |
  Select-Object DeviceInterfaceGUID, DeviceInterfaceGUIDs

# Who is listening on the ADB port
Get-NetTCPConnection -LocalPort 5037 -State Listen
Get-CimInstance Win32_Process -Filter "Name='adb.exe'"
```

## Fix (requires administrator)

```powershell
$id  = 'USB\VID_1782&PID_4003&MI_01\<instance-specific-part>'
$key = "HKLM:\SYSTEM\CurrentControlSet\Enum\$id\Device Parameters"

# Back up first
reg export "HKLM\SYSTEM\CurrentControlSet\Enum\$id\Device Parameters" .\adb-guid-backup.reg /y

New-ItemProperty -Path $key -Name DeviceInterfaceGUIDs `
  -PropertyType MultiString `
  -Value @('{f72fe0d4-cbcb-407d-8814-9ed673d0dd6b}') -Force

pnputil /restart-device "$id"

adb kill-server
adb start-server
adb devices -l
```

If `pnputil` reports that a system reboot is needed, reboot Windows, then replug
the phone. If the device node was removed with `pnputil /remove-device`, a physical
replug is required for Windows to re-enumerate it with the new GUID.

## Kill competing ADB servers

```powershell
Get-Process adb -ErrorAction SilentlyContinue | Stop-Process -Force
adb start-server
adb devices -l
```

Never start an ADB server on a non-default port during a debloat session.

## Expected result

```
<SERIAL>    device product:... model:...
```

If the state says `unauthorized`, unlock the phone, toggle USB debugging off/on,
and accept the prompt with *Always allow from this computer*.
