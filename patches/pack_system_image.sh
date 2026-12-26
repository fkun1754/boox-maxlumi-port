#!/usr/bin/env bash
set -euo pipefail

# Inject system_overlay/ files (and optional patched framework.jar) into a raw ext4 system.img,
# validate with e2fsck, and convert to Android sparse image (.simg).
#
# Usage:
#   ./pack_system_image.sh <raw_system.img> <out_system.simg> [patched_framework.jar]

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 <raw_system.img> <out_system.simg> [patched_framework.jar]" >&2
  exit 1
fi

IMG="$1"
OUT_SIMG="$2"
FRAMEWORK_JAR="${3:-}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OVERLAY="$REPO_ROOT/system_overlay"

TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

for rel in \
  "etc/init/init.lumi1_compat.rc" \
  "etc/permissions/android.hardware.fingerprint.xml" \
  "bin/init.lumi1_hdmi.sh" \
  "bin/init.lumi1_power.sh" \
  "bin/init.lumi1_charge_guard.sh"
do
  mkdir -p "$TMPDIR/$(dirname "$rel")"
  sed 's/\r$//' "$OVERLAY/$rel" > "$TMPDIR/$rel"
done

debugfs -w "$IMG" <<EOF
rm /system/etc/init/init.lumi1_compat.rc
write $TMPDIR/etc/init/init.lumi1_compat.rc /system/etc/init/init.lumi1_compat.rc
set_inode_field /system/etc/init/init.lumi1_compat.rc uid 0
set_inode_field /system/etc/init/init.lumi1_compat.rc gid 0
set_inode_field /system/etc/init/init.lumi1_compat.rc mode 0100644
ea_set /system/etc/init/init.lumi1_compat.rc security.selinux "u:object_r:system_file:s0\000"

rm /system/etc/permissions/android.hardware.fingerprint.xml
write $TMPDIR/etc/permissions/android.hardware.fingerprint.xml /system/etc/permissions/android.hardware.fingerprint.xml
set_inode_field /system/etc/permissions/android.hardware.fingerprint.xml uid 0
set_inode_field /system/etc/permissions/android.hardware.fingerprint.xml gid 0
set_inode_field /system/etc/permissions/android.hardware.fingerprint.xml mode 0100644
ea_set /system/etc/permissions/android.hardware.fingerprint.xml security.selinux "u:object_r:system_file:s0\000"

rm /system/bin/init.lumi1_hdmi.sh
write $TMPDIR/bin/init.lumi1_hdmi.sh /system/bin/init.lumi1_hdmi.sh
set_inode_field /system/bin/init.lumi1_hdmi.sh uid 0
set_inode_field /system/bin/init.lumi1_hdmi.sh gid 0
set_inode_field /system/bin/init.lumi1_hdmi.sh mode 0100755
ea_set /system/bin/init.lumi1_hdmi.sh security.selinux "u:object_r:system_file:s0\000"

rm /system/bin/init.lumi1_power.sh
write $TMPDIR/bin/init.lumi1_power.sh /system/bin/init.lumi1_power.sh
set_inode_field /system/bin/init.lumi1_power.sh uid 0
set_inode_field /system/bin/init.lumi1_power.sh gid 0
set_inode_field /system/bin/init.lumi1_power.sh mode 0100755
ea_set /system/bin/init.lumi1_power.sh security.selinux "u:object_r:system_file:s0\000"

rm /system/bin/init.lumi1_charge_guard.sh
write $TMPDIR/bin/init.lumi1_charge_guard.sh /system/bin/init.lumi1_charge_guard.sh
set_inode_field /system/bin/init.lumi1_charge_guard.sh uid 0
set_inode_field /system/bin/init.lumi1_charge_guard.sh gid 0
set_inode_field /system/bin/init.lumi1_charge_guard.sh mode 0100755
ea_set /system/bin/init.lumi1_charge_guard.sh security.selinux "u:object_r:system_file:s0\000"
EOF

if [ -n "$FRAMEWORK_JAR" ]; then
  debugfs -w "$IMG" <<EOF
rm /system/framework/framework.jar
write $FRAMEWORK_JAR /system/framework/framework.jar
set_inode_field /system/framework/framework.jar uid 0
set_inode_field /system/framework/framework.jar gid 0
set_inode_field /system/framework/framework.jar mode 0100644
ea_set /system/framework/framework.jar security.selinux "u:object_r:system_file:s0\000"
EOF
fi

e2fsck -fn "$IMG"
img2simg "$IMG" "$OUT_SIMG"
echo "OK: packed $OUT_SIMG"
