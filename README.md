<p align="center">
  <img src="assets/floating-logos-v3.svg" alt="Floating itel, Android and broom icons" width="720">
</p>

<h1 align="center">itel A665L / A70 Advanced Debloat Playbook</h1>

<p align="center">
  <strong>A step-by-step, evidence-based playbook for deeply debloating a locked, non-rooted itel A665L / A70 using ADB only. The method generalizes to other locked Unisoc/Transsion devices with package names adjusted to the target.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/device-itel%20A665L%20(A70)-FF073C?style=for-the-badge" alt="Device">
  <img src="https://img.shields.io/badge/chipset-Unisoc%20T603-8A2BE2?style=for-the-badge" alt="Chipset">
  <img src="https://img.shields.io/badge/android-13-3DDC84?style=for-the-badge" alt="Android">
  <img src="https://img.shields.io/badge/method-ADB%20only-22D3EE?style=for-the-badge" alt="Method">
  <img src="https://img.shields.io/badge/status-verified%20state-brightgreen?style=for-the-badge" alt="Verified">
</p>

<p align="center"><strong>No root. No bootloader unlock. No flashing. No wipe of <code>/system</code>.</strong></p>

---

## Result on the reference device

| Metric | Before | After |
|---|---|---|
| Installed packages | 253 | 172 |
| Google services / Play Store / YouTube / Chrome / Gboard | present | removed for user 0 |
| Facebook services | present | removed |
| Transsion/itel bloat front ends | present | removed or disabled |
| Free storage | ~38 GB | 105 GB |
| Available RAM | ~1.6 GB | ~1.75 GB |
| Boot after every batch | — | `boot_completed=1` |

The removed apps are gone across repeated reboots, no removed package is running or
has scheduled alarms, and OTA was disabled so updates do not silently restore them.

---

## Hard limits — read before starting

1. **Permanent deletion is impossible on a locked bootloader.** `/system` is
   read-only and only the OEM can write there. This is per-user removal.
2. **A factory reset restores everything.** The only thing that can be done about
   that without root is disabling OTA updates.
3. **Some Transsion framework packages must never be uninstalled.** They hold
   classes that `system_server` loads during boot:
   `com.transsion.tranengine`, `com.transsion.tabe`, `com.transsion.phoenix`,
   `com.hoffnung`, `com.transsion.batterylab`, `com.transsion.systemupdate`.
   Disable them only, and only after the device has booted at least once.
4. **`com.google.android.setupwizard` must never be removed before the first boot
   after a factory reset.** Doing so triggers Android Rescue Party.
5. **Launcher replacement is not possible without root** on this ROM — the stock
   itel launcher is hardcoded as Home.
6. **microG cannot be installed over the stock GMS signature** without root.
7. **Transsion `Griffin/ComponentManager` drops `SMS_DELIVER` to third-party
   apps** on this ROM. A user-installed SMS replacement can be default and fully
   permissioned and still never receive a code. On a rooted device the fix is to
   promote it to a system app; see
   [docs/07-comms-recovery.md](docs/07-comms-recovery.md).

See [docs/05-failure-cases.md](docs/05-failure-cases.md) for the two boot failures
this playbook was built around.

---

## Quick start

```powershell
# 1. Install platform-tools and put adb on PATH
adb devices                       # must show <serial>  device

# 2. Verify the device and capture a baseline
./scripts/debloat.ps1 -Action audit -OutDir ./state

# 3. Snapshot package state (rollback reference)
./scripts/debloat.ps1 -Action snapshot -OutDir ./state

# 4. Review the target lists in ./data before doing anything
# 5. Dry run, then apply
./scripts/debloat.ps1 -Action uninstall -Mode dryrun
./scripts/debloat.ps1 -Action uninstall -Mode apply

# 6. Reboot and VERIFY before doing anything else
adb reboot
./scripts/debloat.ps1 -Action verify

# 7. Optional: disable Transsion framework packages one at a time
./scripts/debloat.ps1 -Action disable -Targets ./data/targets-framework-disable.txt
```

**Always use `-Mode dryrun` first.** The apply mode changes the phone.

---

## Repository layout

```
README.md                          this document
docs/
  01-device-and-limits.md          what is and is not possible
  02-adb-link-fix.md               Windows device-interface GUID fix
  03-audit-and-targets.md          how the package list was vetted
  04-debloat-method.md             uninstall vs disable, batching, verification
  05-failure-cases.md              Rescue Party and boot-loop postmortems
  06-verify-and-rollback.md        commands to prove state and undo changes
  07-comms-recovery.md             dialer and SMS delivery after wipe/root/debloat
scripts/
  debloat.ps1                      generic preflight/audit/snapshot/uninstall/disable/verify
data/
  targets-safe.txt                 100 vetted package names (88 present after wipe)
  targets-framework-disable.txt    framework packages: disable only
assets/
  floating-logos-v3.svg            animated three-icon banner, current
  floating-logos.svg               previous banner build
  itel-logo.svg                    itel wordmark cutout
  android-logo.svg                 AOSP robot cutout
  debloat-icon.svg                 Font Awesome broom cutout, cyan
  logo.svg                         legacy square logo
LICENSE                            MIT
```

---

## Attribution

Package classifications were cross-checked against the
[Universal Android Debloater Next Generation](https://github.com/Universal-Debloater-Alliance/universal-android-debloater-next-generation)
`uad_lists.json`. Their wiki and FAQ define the disable-vs-uninstall method used here.
The Windows ADB GUID fix comes from documented guidance on device-interface GUID
registration for ADB on Windows.

The banner uses the same three-cutout floating layout as the root playbook: the
itel 2023 logo (itel Mobile, public-domain text logo via Wikimedia Commons), the
AOSP Android robot (Wikimedia Commons), and the Font Awesome Free solid **broom**
icon (CC BY 4.0, recolored cyan). `assets/logo.svg` is the older square mark kept
for reference. Android and itel are trademarks of their respective owners; this
project is not affiliated with either.

## License

MIT — see [LICENSE](LICENSE). Use at your own risk. Back up anything you care about
before running destructive commands.
