# 06 — Verification and rollback

## Prove the phone is healthy

```powershell
adb shell getprop sys.boot_completed        # must be 1
adb shell getprop init.svc.bootanim        # must be stopped
adb devices -l                              # <serial>  device
adb shell getprop ro.product.model
```

## Prove the removed apps are gone

```powershell
adb shell pm list packages | Select-String "com.google.android.gms"
adb shell pm list packages | Select-String "com.android.vending"
adb shell pm list packages | Select-String "com.google.android.youtube"
adb shell pm list packages | Select-String "com.android.chrome"
# empty output = gone
```

## Prove nothing is running

```powershell
adb shell ps -A | Select-String "gms|youtube|chrome|facebook|tranengine|hoffnung"
```

## Prove no alarms are scheduled

```powershell
adb shell dumpsys alarm | Select-String "gms|youtube|chrome|facebook"
```

Stale alarm entries for disabled packages are harmless: disabled components cannot
be started by an alarm.

## Snapshot and compare

```powershell
adb shell pm list packages        > state/packages.txt
adb shell pm list packages -s     > state/system.txt
adb shell pm list packages -3     > state/third.txt
adb shell pm list packages -d     > state/disabled.txt
```

Diff these after any change. Unexpected changes mean something re-enabled itself.

## Rollback

Single package:

```powershell
adb shell pm install-existing --user 0 <package>   # undo uninstall
adb shell pm enable <package>                      # undo disable
```

Everything from a snapshot:

```powershell
Get-Content state/disabled.txt | ForEach-Object {
  $p = $_ -replace '^package:',''
  adb shell pm enable $p
}
```

## Resources

```powershell
adb shell cat /proc/meminfo | Select-String "MemAvailable|MemFree"
adb shell df -h /storage/emulated
```

Reference result after the full pass: 105 GB free, ~1.75 GB available RAM.

## Honest guarantee statement

This playbook can prove the current state. It cannot guarantee that a future
factory reset, OTA, or privileged system component will never restore a package.
The only way to guarantee permanent removal is root or an unlocked bootloader,
which this device does not permit.
