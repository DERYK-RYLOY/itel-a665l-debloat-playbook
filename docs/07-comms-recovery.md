# 07 — Calls and SMS after a wipe/root/debloat pass

This document covers the two communication failures observed on the reference
device after the BootROM unlock and the systemless debloat pass:

- no incoming SMS, including one-time sign-in codes
- no calling/dialer app in the launcher

Both are recoverable without restoring a factory image.

## 1. What actually broke it

### The dialer

The BootROM unlock wipes user data. Any dialer installed as a user app is removed
by that wipe. The stock ROM on this build has no `DIAL` activity of its own:

```sh
pm query-activities -a android.intent.action.DIAL
# No activities found

cmd role get-role-holders android.app.role.DIALER
# (empty)
```

`com.android.phone` only declares `DIAL_EMERGENCY`; `com.unisoc.phone`
(`/system_ext/priv-app/UniTelephony`) is the telephony service, not a dialer UI.
The debloat target lists never contained a dialer, so this loss comes from the
unlock wipe, not from debloating.

### The SMS receiver

The debloat pass removes `com.google.android.apps.messaging` /
`com.google.android.gms` and installs Fossify Messages as the listed replacement.
Fossify Messages was correctly set as default SMS app with all runtime
permissions granted, and the radio was healthy:

```text
UNSOL_RESPONSE_NEW_SMS
SMS_ACKNOWLEDGE success = true
GsmInboundSmsHandler: Delivering SMS to: org.fossify.messages
  org.fossify.messages.receivers.SmsReceiver
BroadcastQueue: Finished with ordered broadcast
  android.provider.Telephony.SMS_DELIVER ... receivers:([])
Griffin/ComponentManager: Limit receiveBroadcast:
  android.provider.Telephony.SMS_DELIVER for
  org.fossify.messages/.receivers.SmsReceiver from sys, 3rd-nomral
```

`Griffin/ComponentManager` lives in `system_server` on this Transsion ROM. It
drops the ordered `SMS_DELIVER` broadcast for any app it classifies as
`3rd-normal`. The message is acknowledged on the network and deleted from the
raw table, so the sender sees success and the phone shows nothing. There is no
user-facing switch for this gate.

A system app is not classified as `3rd-normal`, so promoting the replacement SMS
app to `/system/priv-app` removes the block. On this device `/system` is a full
read-only erofs partition, so the clean reversible way is a Magisk module.

## 2. Restore the dialer

Install Fossify Phone (same suite as the other replacements on this device):

```powershell
Invoke-WebRequest https://f-droid.org/repo/org.fossify.phone_22.apk -OutFile org.fossify.phone_22.apk
adb install -r org.fossify.phone_22.apk
adb shell cmd role add-role-holder android.app.role.DIALER org.fossify.phone
```

If the role command is refused, open Phone once and accept the
"default dialer" prompt.

Verify:

```powershell
adb shell cmd role get-role-holders android.app.role.DIALER
# org.fossify.phone

adb shell cmd package resolve-activity --brief -a android.intent.action.DIAL -d tel:
# org.fossify.phone/.activities.DialpadActivity
```

## 3. Promote Fossify Messages to a system app

Prerequisites: root granted to `com.android.shell`, Magisk installed, and the
`itel-deep-debloat` module already active. Nothing is written to real `/system`.

Push this script and run it as root:

```sh
# promote-sms.sh
P=$(pm path org.fossify.messages | sed 's/^package://')
MOD=/data/adb/modules/fossify_system_sms
rm -rf "$MOD"
mkdir -p "$MOD/system/priv-app/FossifyMessages"
cp "$P" "$MOD/system/priv-app/FossifyMessages/FossifyMessages.apk"
chmod 644 "$MOD/system/priv-app/FossifyMessages/FossifyMessages.apk"
chmod 755 "$MOD/system/priv-app/FossifyMessages"
cat > "$MOD/module.prop" <<'EOF'
id=fossify_system_sms
name=Fossify Messages as system app
version=1.0
versionCode=1
author=Focus
description=Places Fossify Messages in system/priv-app so Transsion ComponentManager treats it as system, allowing SMS_DELIVER. Remove in Magisk to undo.
EOF
chmod 644 "$MOD/module.prop"
```

```powershell
adb push promote-sms.sh /data/local/tmp/promote-sms.sh
adb shell su -c sh /data/local/tmp/promote-sms.sh
adb reboot
```

After reboot, confirm the module mounted and remove the stale user copy so the
package manager selects the system APK:

```sh
ls -l /system/priv-app/FossifyMessages/
# FossifyMessages.apk must exist

P=$(pm path org.fossify.messages | sed 's/^package://')
case "$P" in
  /data/app/*) rm -rf "$(dirname "$P")" ;;
esac
```

Reboot once more, then verify:

```powershell
adb shell pm path org.fossify.messages
# package:/system/priv-app/FossifyMessages/FossifyMessages.apk

adb shell cmd role get-role-holders android.app.role.SMS
# org.fossify.messages

adb shell dumpsys package org.fossify.messages | grep codePath
# codePath=/system/priv-app/FossifyMessages
```

Request a fresh one-time code and watch the delivery path:

```powershell
adb logcat -d -b all | Select-String 'SMS_DELIVER|Griffin/ComponentManager|SmsReceiver'
# expect "Delivering SMS to: org.fossify.messages"
# expect no "Limit receiveBroadcast ... SMS_DELIVER"
```

## 4. Rollback

Disable or remove `fossify_system_sms` in Magisk and reboot. The user-installed
Fossify Messages can then be installed again normally; SMS delivery will be
subject to the `3rd-normal` gate once more.

## 5. Note on the mobile-data icon

A missing or unlit data icon is not proof that data is down. On the reference
device the framework showed a healthy cellular network agent while the status
bar icon looked inactive:

```text
NetworkAgentInfo ni{MOBILE[LTE] CONNECTED extra: internet}
  validated, IP 10.74.27.157, DNS from carrier
mDataConnectionState=2
```

Verify with `dumpsys connectivity` and `settings get global mobile_data` before
changing APNs. Wi-Fi being connected also suppresses the cellular icon on this
ROM.
