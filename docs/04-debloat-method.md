# 04 — Debloat method

## Two operations, not one

### Uninstall (per user)

```
adb shell pm uninstall --user 0 <package>
```

Use for ordinary bloat that nothing depends on at boot: OEM front ends, ad/telemetry
services, Play Store, GMS, stock apps with replacements installed. Verify absence
with `pm list packages`; verify no process with `ps -A`.

Rollback:

```
adb shell pm install-existing --user 0 <package>
```

### Disable (reversible, keeps APK available)

```
adb shell am force-stop <package>
adb shell pm clear --user 0 <package>
adb shell pm disable-user --user 0 <package>
```

Use for framework packages that `system_server` loads classes from. Disabling stops
the app from running but leaves its APK path available, so boot keeps working.

Rollback:

```
adb shell pm enable <package>
```

`pm clear` can be denied for some packages (`SecurityException: CLEAR_APP_USER_DATA`).
That is not fatal — continue to the disable step and log it.

## Batching and gates

- Batches of 8–10 packages.
- Preflight every batch: exactly one device, expected serial if configured,
  shell uid 2000, battery >= 30% while USB powered (50% otherwise).
- Abort on the first *system* failure (device lost, serial mismatch, command fails).
- Per-package failures (protected package, clear denied) are logged and skipped.
- Reboot and verify `sys.boot_completed=1` after every batch.
- Never reboot while an ADB link is unstable.

## Order that works

1. Restore/verify the ADB link (doc 02).
2. Full boot, `boot_completed=1` — especially after a factory reset.
3. Install F-Droid and all replacements; set default keyboard.
4. Uninstall the proven-safe list in batches, reboot between batches.
5. Verify boot and core apps after each batch.
6. Only then, optionally, disable framework packages one at a time with a reboot
   check after each.
7. Final verification: packages, processes, alarms, storage, RAM.

## What "no bloat running" means in practice

After the final reboot on the reference device:

```
GMS / Play Store / YouTube / Chrome / Facebook processes:  0
Transsion framework processes (except tabe):               0
alarms from removed packages:                              0
```

One Transsion process (`com.transsion.tabe`) is declared persistent by the ROM and
keeps running even when disabled; without root it cannot be killed. That is a
documented residual, not a regression.
