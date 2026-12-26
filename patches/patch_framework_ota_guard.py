#!/usr/bin/env python3
"""
Apply BOOX MaxLumi (1st Gen) V4.2 framework.jar (classes2.dex) smali patches:
  1. Exempt com.onyx.android.monitor from ApplicationFreezeHelper (AutoFreeze).
  2. Block RecoverySystem.installPackage(...) so OTA notifications still work
     while accidental OTA installs can never reboot to recovery or damage partitions
     (Factory Reset / rebootWipeUserData remains unaffected).
  3. Block UpdateEngine.applyPayload(...) for both overloads.

Usage:
  python patch_framework_ota_guard.py --smali-dir <path/to/c2_out/smali>
"""
import argparse
import os
import sys


def patch_autofreeze(smali_dir: str) -> None:
    afh_path = os.path.join(smali_dir, "android", "onyx", "utils", "ApplicationFreezeHelper.smali")
    with open(afh_path, "r", encoding="utf-8") as f:
        src = f.read()

    sep = "\r\n" if "\r\n" in src else "\n"
    marker = "cond_v7_not_monitor"
    if marker in src:
        print("SKIP (already patched): ApplicationFreezeHelper.smali")
        return

    anchor = "    check-cast v1, Ljava/lang/String;"
    idx = src.find("disableAppsAsUser(")
    if idx == -1:
        raise RuntimeError("disableAppsAsUser not found in ApplicationFreezeHelper.smali")
    pos = src.find(anchor, idx)
    if pos == -1:
        raise RuntimeError("check-cast v1 anchor not found in disableAppsAsUser")

    end_pos = pos + len(anchor)
    inject = """

    const-string v2, "com.onyx.android.monitor"

    invoke-virtual {v2, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v2

    if-eqz v2, :cond_v7_not_monitor

    goto :goto_0

    :cond_v7_not_monitor""".replace("\n", sep)

    src = src[:end_pos] + inject + src[end_pos:]
    with open(afh_path, "w", encoding="utf-8") as f:
        f.write(src)
    print("OK: patched ApplicationFreezeHelper.smali")


def patch_ota_guard(smali_dir: str) -> None:
    rs_path = os.path.join(smali_dir, "android", "os", "RecoverySystem.smali")
    with open(rs_path, "r", encoding="utf-8") as f:
        src = f.read()

    sep = "\r\n" if "\r\n" in src else "\n"
    rs_marker = "OTA installation blocked on MaxLumi1 V4.2 port"
    if rs_marker in src:
        print("SKIP (already patched): RecoverySystem.smali")
    else:
        method_sig = ".method public static whitelist installPackage(Landroid/content/Context;Ljava/io/File;Z)V"
        idx = src.find(method_sig)
        if idx == -1:
            raise RuntimeError("RecoverySystem.installPackage(Context, File, boolean) not found")
        anchor = "    sget-object v0, Landroid/os/RecoverySystem;->sRequestLock:Ljava/lang/Object;"
        pos = src.find(anchor, idx)
        if pos == -1:
            raise RuntimeError("sRequestLock anchor not found")
        inject = """    const-string v0, "RecoverySystem"

    const-string v1, "OTA installation blocked on MaxLumi1 V4.2 port"

    invoke-static {v0, v1}, Landroid/util/Log;->w(Ljava/lang/String;Ljava/lang/String;)I

    new-instance v0, Ljava/io/IOException;

    const-string v1, "OTA installation is disabled on MaxLumi1 V4.2 port to prevent bricking."

    invoke-direct {v0, v1}, Ljava/io/IOException;-><init>(Ljava/lang/String;)V

    throw v0

""".replace("\n", sep)
        src = src[:pos] + inject + src[pos:]
        with open(rs_path, "w", encoding="utf-8") as f:
            f.write(src)
        print("OK: patched RecoverySystem.smali")

    ue_path = os.path.join(smali_dir, "android", "os", "UpdateEngine.smali")
    with open(ue_path, "r", encoding="utf-8") as f:
        src = f.read()

    sep = "\r\n" if "\r\n" in src else "\n"
    ue_marker = "OTA applyPayload blocked on MaxLumi1 V4.2 port"
    if ue_marker in src:
        print("SKIP (already patched): UpdateEngine.smali")
    else:
        for sig in [
            ".method public whitelist applyPayload(Landroid/content/res/AssetFileDescriptor;[Ljava/lang/String;)V",
            ".method public whitelist applyPayload(Ljava/lang/String;JJ[Ljava/lang/String;)V",
        ]:
            idx = src.find(sig)
            if idx == -1:
                raise RuntimeError(f"Method not found: {sig}")
            anchor = "    :try_start_0"
            pos = src.find(anchor, idx)
            if pos == -1:
                raise RuntimeError(f":try_start_0 not found in {sig}")
            inject = """    const-string v0, "UpdateEngine"

    const-string v1, "OTA applyPayload blocked on MaxLumi1 V4.2 port"

    invoke-static {v0, v1}, Landroid/util/Log;->w(Ljava/lang/String;Ljava/lang/String;)I

    new-instance v0, Ljava/lang/RuntimeException;

    const-string v1, "OTA installation is disabled on MaxLumi1 V4.2 port to prevent bricking."

    invoke-direct {v0, v1}, Ljava/lang/RuntimeException;-><init>(Ljava/lang/String;)V

    throw v0

""".replace("\n", sep)
            src = src[:pos] + inject + src[pos:]
        with open(ue_path, "w", encoding="utf-8") as f:
            f.write(src)
        print("OK: patched UpdateEngine.smali")


def main() -> int:
    parser = argparse.ArgumentParser(description="Patch BOOX V4.2 framework.jar smali")
    parser.add_argument("--smali-dir", required=True, help="Path to decoded classes2.dex smali directory")
    args = parser.parse_args()
    patch_autofreeze(args.smali_dir)
    patch_ota_guard(args.smali_dir)
    return 0


if __name__ == "__main__":
    sys.exit(main())
