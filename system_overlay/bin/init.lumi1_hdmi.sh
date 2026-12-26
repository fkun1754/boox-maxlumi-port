#!/system/bin/sh
# Bake lumi1-hdmi-fix (VNDK v29 android.hidl.memory@1.0-impl.so) into /vendor/lib{,64}/hw
# Runs on post-fs before class hal (vendor.camera-provider-2-4) starts.
# Copies original /vendor/lib{,64}/hw (~7.8MB each) to a tmpfs staging dir under /dev,
# mounts tmpfs on /vendor/lib{,64}/hw (no bind-mount peer -> zero MS_SHARED propagation),
# restores all original files + adds android.hidl.memory@1.0-impl.so + vendor_file label.

mount_hw_dir() {
    DIR="$1"
    SRC_SO="$2"
    [ -e "$DIR/android.hidl.memory@1.0-impl.so" ] && return 0
    [ -d "$DIR" ] || return 0
    [ -f "$SRC_SO" ] || return 0

    STAGE="/dev/.lumi1_hdmi_stage_$(echo "$DIR" | tr '/' '_')"
    rm -rf "$STAGE" 2>/dev/null
    mkdir -p "$STAGE" || return 1

    cp -a "$DIR"/* "$STAGE/" || { rm -rf "$STAGE"; return 1; }

    if ! mount -t tmpfs -o mode=0755 tmpfs "$DIR"; then
        rm -rf "$STAGE"
        return 1
    fi

    cp -a "$STAGE"/* "$DIR/"
    rm -rf "$STAGE"

    cp -a "$SRC_SO" "$DIR/android.hidl.memory@1.0-impl.so"
    chmod 0644 "$DIR/android.hidl.memory@1.0-impl.so"
    chown 0:0 "$DIR/android.hidl.memory@1.0-impl.so"
    chown 0:2000 "$DIR" 2>/dev/null

    restorecon -RF "$DIR" 2>/dev/null
    chcon u:object_r:vendor_hal_file:s0 "$DIR" 2>/dev/null
    chcon u:object_r:vendor_file:s0 "$DIR/android.hidl.memory@1.0-impl.so" 2>/dev/null

    mount -o remount,ro "$DIR" 2>/dev/null

    if [ -e "$DIR/android.hidl.memory@1.0-impl.so" ]; then
        echo "LUMI1_HDMI_FIX_VERIFIED=$DIR" > /dev/kmsg
    else
        echo "LUMI1_HDMI_FIX_FAILED=$DIR" > /dev/kmsg
    fi
}

mount_hw_dir /vendor/lib/hw /system/etc/lumi1_hdmi/lib/android.hidl.memory@1.0-impl.so
mount_hw_dir /vendor/lib64/hw /system/etc/lumi1_hdmi/lib64/android.hidl.memory@1.0-impl.so
