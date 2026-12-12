# 03 — Audit and target selection

Never remove packages from a generic internet list without checking what is actually
installed on the target device. The reference workflow was:

1. Dump all packages:
   ```powershell
   adb shell pm list packages > packages.txt
   adb shell pm list packages -s > packages-system.txt
   adb shell pm list packages -3 > packages-third.txt
   adb shell pm list packages -d > packages-disabled.txt
   ```
2. Cross-check every candidate against the maintained UAD-NG list
   (`resources/assets/uad_lists.json` in that repository). Removal tiers are:
   `Recommended`, `Advanced`, `Expert`, `Unsafe`.
3. Cross-check again against a manually vetted KEEP list for this device
   (radio, IMS, camera, biometrics, WebView, installer, permission controller,
   launcher, core Google overlays).
4. Remove from scope anything classified `Unsafe`, anything not present on the
   device, and anything already disabled.

## Tier decisions used here

| Tier | Count on reference device | Decision |
|---|---|---|
| Recommended | 62 | safe to uninstall for user 0 |
| Advanced | 16 | uninstall in small batches, reboot between |
| Expert | 9 | includes GMS/GSF/Play Store — explicit confirmation required |
| Unsafe | 3 | never touch |
| Not in list | 3 | leave alone |
| Held for replacements | 6 | keyboard, SMS, gallery, two calendars, TTS |

## Replacements must come first

Install and configure replacements **before** removing the stock app:

| Removed | Replacement |
|---|---|
| Gboard | Fossify Keyboard / AnySoftKeyboard / HeliBoard |
| Google Messages | Fossify Messages / Simple SMS Messenger |
| gallery20 | Fossify Gallery / Simple Gallery |
| calendars | Fossify Calendar / Simple Calendar |
| Chrome | Fennec / FOSS Browser |
| Google TTS | any F-Droid TTS engine, or accept loss of speech |

Set the keyboard default before removing Gboard:

```powershell
adb shell ime enable  org.fossify.keyboard/.services.SimpleKeyboardIME
adb shell ime set      org.fossify.keyboard/.services.SimpleKeyboardIME
adb shell settings get secure default_input_method
```

## The critical extra rule

Some packages are safe to **disable** but unsafe to **uninstall**, because other
system code loads classes from their APK at boot. On Transsion devices that includes
`tranengine`, `tabe`, `phoenix`, `hoffnung`, `batterylab`, `systemupdate`.
Those go in `data/targets-framework-disable.txt`, never in the uninstall list.
See [05-failure-cases.md](05-failure-cases.md).
