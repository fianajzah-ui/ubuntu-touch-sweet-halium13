#!/sbin/sh
# Ubuntu Touch (sweet, Halium 13) - locked 2-file /data layout installer
# ONLY: check /data ext4, copy rootfs+android-rootfs from OTG to /data, flash boot.img.
# FORBIDDEN: format/wipe, super, vbmeta, dtbo, recovery, userdata image.

OUTFD="$2"
ZIPFILE="$3"

ui_print() {
  echo "ui_print $1" >&"$OUTFD"
  echo "ui_print" >&"$OUTFD"
}

abort() {
  ui_print "ERROR: $1"
  ui_print "Aborting. No format, no wipe, no other partition touched."
  exit 1
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || abort "Required command not found: $1"
}

ui_print "============================================="
ui_print "  Ubuntu Touch sweet (Halium 13) installer"
ui_print "  Layout: 2-file /data, boot.img only"
ui_print "============================================="

require_cmd mount
require_cmd grep
require_cmd dd
require_cmd sha256sum
require_cmd sync
require_cmd unzip

# 1) Check /data mounted and ext4
ui_print "[1/6] Checking /data is mounted as ext4..."
DATA_LINE="$(mount | grep ' /data ' || true)"
[ -n "$DATA_LINE" ] || abort "/data is not mounted. Mount /data in recovery (ext4) and retry. Do NOT format."
echo "$DATA_LINE" | grep -q 'type ext4' || abort "/data is not ext4. mount line: $DATA_LINE . Do NOT format automatically; make /data ext4 unencrypted then retry."
ui_print "OK: /data is ext4"

# 2) Find images on OTG/external storage
ui_print "[2/6] Searching for rootfs.img and android-rootfs.img on OTG/external..."
CANDIDATES="/usb_otg /usbstorage /external_sd /mnt/media_rw /mnt/usb_otg /mnt/usbstorage /storage/usbotg /storage/usb_otg"
ROOTFS_SRC=""
ANDROID_SRC=""

find_file() {
  name="$1"
  for base in $CANDIDATES; do
    [ -d "$base" ] || continue
    found="$(find "$base" -maxdepth 4 -type f -name "$name" 2>/dev/null | head -n 1 || true)"
    if [ -n "$found" ]; then
      echo "$found"
      return 0
    fi
  done
  return 1
}

ROOTFS_SRC="$(find_file rootfs.img || true)"
ANDROID_SRC="$(find_file android-rootfs.img || true)"
[ -n "$ROOTFS_SRC" ] || abort "rootfs.img not found. Checked: $CANDIDATES"
[ -n "$ANDROID_SRC" ] || abort "android-rootfs.img not found. Checked: $CANDIDATES"
ui_print "Found rootfs: $ROOTFS_SRC"
ui_print "Found android-rootfs: $ANDROID_SRC"

# 3) Verify sha256
ui_print "[3/6] Verifying SHA256..."
ROOTFS_EXPECTED="__ROOTFS_SHA__"
ANDROID_EXPECTED="__ANDROID_SHA__"

ROOTFS_ACTUAL="$(sha256sum "$ROOTFS_SRC" | awk '{print $1}')"
[ "$ROOTFS_ACTUAL" = "$ROOTFS_EXPECTED" ] || abort "rootfs.img SHA256 mismatch. expected=$ROOTFS_EXPECTED actual=$ROOTFS_ACTUAL"
ui_print "OK: rootfs.img SHA256 match"

ANDROID_ACTUAL="$(sha256sum "$ANDROID_SRC" | awk '{print $1}')"
[ "$ANDROID_ACTUAL" = "$ANDROID_EXPECTED" ] || abort "android-rootfs.img SHA256 mismatch. expected=$ANDROID_EXPECTED actual=$ANDROID_ACTUAL"
ui_print "OK: android-rootfs.img SHA256 match"

# 4) Copy to /data
ui_print "[4/6] Copying images to /data (this may take a while)..."
cp -f "$ROOTFS_SRC" /data/rootfs.img || abort "Failed to copy rootfs.img to /data"
cp -f "$ANDROID_SRC" /data/android-rootfs.img || abort "Failed to copy android-rootfs.img to /data"
sync
[ -f /data/rootfs.img ] || abort "/data/rootfs.img missing after copy"
[ -f /data/android-rootfs.img ] || abort "/data/android-rootfs.img missing after copy"
ui_print "OK: copied and synced"

# 5) Flash boot.img from zip
ui_print "[5/6] Flashing boot.img to boot partition..."
BOOT_PART=""
if [ -b /dev/block/bootdevice/by-name/boot ]; then
  BOOT_PART="/dev/block/bootdevice/by-name/boot"
elif [ -b /dev/block/by-name/boot ]; then
  BOOT_PART="/dev/block/by-name/boot"
else
  abort "Boot partition not found (/dev/block/bootdevice/by-name/boot or /dev/block/by-name/boot)"
fi
ui_print "Boot partition: $BOOT_PART"

rm -f /tmp/sweet-boot.img
unzip -p "$ZIPFILE" boot.img > /tmp/sweet-boot.img || abort "Failed to extract boot.img from zip"
[ -s /tmp/sweet-boot.img ] || abort "Extracted boot.img is empty"
BOOT_LOCAL_SHA="$(sha256sum /tmp/sweet-boot.img | awk '{print $1}')"
[ "$BOOT_LOCAL_SHA" = "__BOOT_SHA__" ] || abort "boot.img inside zip SHA256 mismatch: $BOOT_LOCAL_SHA"

dd if=/tmp/sweet-boot.img of="$BOOT_PART" bs=4M || abort "dd failed writing boot.img to $BOOT_PART"
sync
rm -f /tmp/sweet-boot.img
ui_print "OK: boot.img flashed"

# 6) Done
ui_print "[6/6] Done."
ui_print "Installed: /data/rootfs.img + /data/android-rootfs.img + boot.img"
ui_print "NOT touched: super, vbmeta, dtbo, recovery, userdata image."
ui_print "Reboot system now (do NOT format data)."
ui_print "If AVB blocks boot, flash MIUI TKFIDXM vbmeta with --disable-verity --disable-verification."
exit 0
