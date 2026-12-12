# 05 — Failure cases and postmortems

## Failure 1 — Rescue Party after a factory reset

Symptom: recovery shows a red message saying the system cannot load and asks to
wipe the phone, reason `rescue party`.

Cause: `com.google.android.setupwizard` was removed before the device had completed
its first boot after a factory reset. That package is needed to complete first boot
on this ROM.

Fix: perform the requested wipe, let the phone boot fully, and keep SetupWizard.
Never remove it before first boot. Removing it later, on an already-set-up device,
does not trigger this.

## Failure 2 — Infinite boot animation, no Rescue Party

Symptom: `boot_completed` stays empty, `init.svc.bootanim=running`, ADB stays up.
Logcat shows:

```
TranInstanceHelper: Failed to instance
  com.transsion.hubcore.linkplus.implement.app.TranActivityThreadLinkplusImpl
  -> ClassNotFoundException
TranInstanceHelper: Failed to instance
  com.transsion.hubcore.magellan.implement.TranSystemServerMagellanImpl
  -> ClassNotFoundException
ProxyStub: getInstance:
  com.transsion.kolun.proxy.ProxyManager -> ClassNotFoundException
```

Cause: the Transsion framework packages were **uninstalled** for user 0. Their APK
paths disappeared from the user package registry, but `system_server` loads classes
from them at boot. Disabling the same packages earlier had been harmless; uninstall
was not.

Attempted in-place rollback failed with:

```
java.lang.IllegalStateException: Cannot broadcast before boot completed
cmd: Failure calling service package: Broken pipe (32)
```

Fix: recovery wipe, rebuild, and only ever disable those packages.

## Failure 3 — `adb devices` empty although Device Manager looks fine

See [02-adb-link-fix.md](02-adb-link-fix.md). Two independent causes were found:
missing ADB device-interface GUID registration, and a stray second ADB server on
port 5038 holding the USB interface.

## Failure 4 — `pm clear` denied

```
java.lang.SecurityException: PID ... does not have permission
android.permission.CLEAR_APP_USER_DATA to clear data of package ...
```

Not fatal. Log it and continue to the disable step.

## Failure 5 — protected packages

- `tech.palm.id`: both clear and disable refused; leave it.
- `com.scorpio.securitycom`: `DELETE_FAILED_INTERNAL_ERROR`; leave it.
- `com.google.android.sdksandbox`: classified Unsafe by UAD-NG; leave it.

## Recovery procedure used repeatedly

```powershell
adb reboot recovery
```

Then on the phone:

1. If *No command* appears: hold **Power**, tap **Volume Up** once.
2. **Wipe data/factory reset** → **Factory data reset** → **Reboot system now**.

If ADB cannot reach recovery, power off and use the device-specific hardware
combination (on this model: hold Power + Volume Up, release Power at the logo while
continuing to hold Volume Up).

After every wipe, let the phone boot fully before installing anything.
