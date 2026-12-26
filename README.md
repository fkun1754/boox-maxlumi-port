# BOOX MaxLumi (1st Gen) — Firmware Port

将 **BOOX MaxLumi2** 新版系统移植到 **BOOX MaxLumi 一代（SDM636，原厂 Android 10 / V3.5）** 的开源补丁仓库与刷机指南。

> Built with **LLM + harness** (`agy`).

## 特性一览 / Features

- **新版 BOOX 系统体验**：`SELinux Enforcing`，保留目标版本全套笔记、阅读器与系统特性。
- **HDMI-in 视频输入 (`Monitor`) 完整修复与优化**：
  - 开机自动挂接 HDMI Camera HAL (`init.lumi1_hdmi.sh`)，热插拔稳定。
  - 移除 `Monitor.apk` 内置的强制刷新模式与对比度覆盖，统一交由系统墨水屏控制中心管理。
  - 解锁系统墨水屏控制中心（应用优化引擎）与全套刷新模式（净清 / 标准 / 极速），并将 `com.onyx.android.monitor` 加入 `ApplicationFreezeHelper` 防冻结白名单。
- **Sunwave 指纹与硬件锁屏密码修复**：
  - 恢复 `/system/etc/permissions/android.hardware.fingerprint.xml`，修复原厂 Sunwave 指纹硬件识别与录入。
  - 在 `on post-fs-data` 阶段补充 `exec_start wait_for_keymaster`，解决非加密 `/data` 下 Keymaster 4.0 HMAC 协商缺失导致的 Gatekeeper `-24` 无法设置锁屏密码/PIN 问题。
- **硬件级旁路供电与充电保护 (`BypassCharge`)**：
  - 开源系统特权应用 `apps/BypassCharge`（包名 `com.lumi1.bypasscharge`），集成系统设置（电池分类）与快捷开关磁贴（QS Tile），**无需任何 Root / `su` 权限**。
  - 后台守护脚本 `init.lumi1_charge_guard.sh` 直接驱动 PM660 (`qpnp-smb2`) 硬件充电限流/停充节点，支持自定义充电上限与旁路供电模式。
- **功耗与调度优化 (`init.lumi1_power.sh`)**：针对 SDM636 墨水屏阅读与外接显示器场景优化 CPU 调频策略。
- **OTA 误升级保护（只提醒、不刷机）**：
  - 保留系统更新检测与新版本红点/更新日志提醒功能。
  - 在 `framework.jar` 底层拦截 `RecoverySystem.installPackage` 与 `UpdateEngine.applyPayload`，即便误点「下载并安装」也会被直接安全拦截，不会写入 `/cache/recovery/command` 或重启进 Recovery 损坏系统（**不影响正常恢复出厂设置**）。
- **非 Root 日常使用体验**：
  - 所有应用与系统功能在**不安装 Magisk App、不授予任何应用 `su` 权限**的状态下均可正常工作。
  - 配套修补版 `boot_magisk_noverity_enforcing_v3.img` 仅用于关闭 `dm-verity` 以及在早期 `init` 阶段挂载硬件兼容脚本与覆盖只读属性。

## 完整镜像下载 / Pre-built Images

由于完整 `system.simg` 约 3.0 GB（超过 GitHub 单文件限制）且包含厂商闭源系统组件，本仓库仅托管开源补丁、脚本与 `BypassCharge` 源码；完整刷机镜像统一托管于 OneDrive 分享目录：

- **OneDrive 镜像目录**：[点击下载镜像（OneDrive）](https://1drv.ms/f/c/fa955b14d368ee98/IgBDSERtpMAhRoCrD8WTiVI4AXACOEvoGTM9qhSnrZshDJA?e=hDB77J)

### 当前版本：BOOX V4.2 (Android 11) — `v9`
- **压缩包**：`BOOX_MaxLumi_V4.2_Port_v9.zip`（1.59 GB）
- **内含文件**：`system_lumi2_v42_v9.simg`、`boot_magisk_noverity_enforcing_v3.img`、`SHA256SUMS.txt`、`FLASH_README.md`

#### SHA-256 校验值

```text
fbf868dd8f162d55623f40b24e3f91b864a72402a98b94dc2f5966f4aac56121  system_lumi2_v42_v9.simg
f0b77bfce393caa7c2c7e3d5e0f174123ca9ca76fd7801ecbeaa542207de49db  boot_magisk_noverity_enforcing_v3.img
b41326ffd605338a252d702c496c06a111a8fe45ba73255e9ec08e22b2ab6607  BOOX_MaxLumi_V4.2_Port_v9.zip
```

## 刷机指南 / Flashing Guide

### 前置条件
1. **仅限 BOOX MaxLumi 一代（SDM636）**，且已解锁 Bootloader。
2. **务必提前备份**原厂 `boot.img`、`system.img` 与个人数据（`/sdcard`）。
3. 电脑已安装 Android `platform-tools`（`adb` / `fastboot`）。

### 刷入步骤

1. 从 OneDrive 下载并解压对应版本压缩包（如 `BOOX_MaxLumi_V4.2_Port_v9.zip`），核对 `SHA256SUMS.txt`。
2. 重启设备进入 Fastboot 模式：
   ```bash
   adb -s <DEVICE_SERIAL> reboot bootloader
   ```
3. 刷入修补版 `boot` 与稀疏 `system` 镜像（**必须携带 `-S 512M` 分片参数**）：
   ```bash
   fastboot -s <DEVICE_SERIAL> flash boot boot_magisk_noverity_enforcing_v3.img
   fastboot -s <DEVICE_SERIAL> -S 512M flash system system_lumi2_v42_v9.simg
   ```
4. **首次从原厂 Android 10 (V3.5) 跨版本升级**时，需要清除用户数据：
   ```bash
   fastboot -s <DEVICE_SERIAL> -w
   ```
   *(若从早期移植版本升级，可跳过 `-w` 保留数据。)*
5. 重启开机：
   ```bash
   fastboot -s <DEVICE_SERIAL> reboot
   ```

## 仓库结构 / Repository Layout

```text
.
├── apps/
│   └── BypassCharge/                  # 开源硬件充电保护 / 旁路供电系统特权应用源码
├── patches/
│   ├── patch_framework_ota_guard.py   # framework.jar (classes2.dex) AutoFreeze 豁免 + OTA 安装拦截补丁
│   └── pack_system_image.sh           # ext4 注入、SELinux 标签设置、e2fsck 校验与 sparse 打包脚本
├── scripts/
│   └── privacy_check.py               # 公开发布前自动化隐私与二进制泄漏自检脚本
├── system_overlay/
│   ├── bin/
│   │   ├── init.lumi1_charge_guard.sh # PM660 qpnp-smb2 硬件充电保护守护脚本
│   │   ├── init.lumi1_hdmi.sh         # HDMI-in Camera HAL 挂接脚本
│   │   └── init.lumi1_power.sh        # SDM636 功耗调度脚本
│   └── etc/
│       ├── init/init.lumi1_compat.rc  # 开机初始化配置（含 wait_for_keymaster）
│       └── permissions/android.hardware.fingerprint.xml
├── LICENSE
└── README.md
```

## 免责声明与许可 / Disclaimer & License

- 刷机有风险，操作前请完整备份原厂镜像与个人数据；如遇异常可通过高通 EDL (9008) 恢复。
- 本仓库内的原创脚本、补丁代码及 `BypassCharge` 应用源码采用 **MIT License** 开源；BOOX / Onyx 官方固件版权归广州文石信息科技有限公司所有，本仓库不包含任何官方闭源二进制文件。
