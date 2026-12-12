# 01 — Device and hard limits

Reference device used to build this playbook:

```
Model:            itel A665L / A70
SoC:              Unisoc T603 (SC9863A family)
Android:          13
Build:            260116V1755 (January 2026 patch)
Bootloader:       locked, sys.oem_unlock_allowed=0
Verified boot:    green
Root:             not available
```

## Why "permanent deletion" is impossible here

All pre-installed APKs live in `/system` (or `/system_ext`, `/product`), which is
mounted read-only. Without an unlocked bootloader or root there is no way to write
to those partitions. ADB can only create a per-user removal record for user 0:

```
pm uninstall --user 0 <package>
```

That makes the package invisible and unusable for that user, and deletes its `/data`
entry, but the APK file remains in the read-only partition. Consequences:

- A factory reset restores every removed package.
- A privileged system component can, in rare cases, re-enable a package.
- OTA updates may restore packages that were only disabled.

Disabling OTA (`com.transsion.systemupdate`) reduces the third risk. The first
cannot be fixed without root.

## Attempts that were investigated and rejected

- Official `fastboot flashing unlock` / identifier-token method: fails on this
  firmware with `Unlock bootloader fail`.
- Unisoc BootROM/CVE-2022-38694 tooling: fails at FDL1 with `CHECK_BAUD FAIL` on
  build `260116V1755`.
- `fastboot erase userdata`: refused by the locked flashing flag
  (`Flashing Lock Flag is locked. Please unlock it first!`).

Do not spend time on these on this firmware unless a new signed method appears.

## What this playbook does not change

- No bootloader unlock, root, custom recovery, or flashing.
- No modification of `/system`.
- No deletion of partitions.
- No guarantee against a future factory reset.
