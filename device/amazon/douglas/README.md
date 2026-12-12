# Android device tree for the Amazon Fire HD 8 (2017) (`douglas`)

```
#
# SPDX-FileCopyrightText: 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
```

LineageOS 18.1 tree for douglas, derived from the amazon-oss `giza`
(Fire HD 8 2016) lineage-18.1 tree. Both use the MT8163 SoC, the same
NT35521 800x1280 panel controller and the MT8163 connsys Wi-Fi/BT.

## Differences from giza

- Kernel: `douglas_defconfig` from amazon-oss/android_kernel_amazon_mt8163 (4.9).
- Partitions: recovery 17340416 and system 1692925952 bytes (from mt8163-dev lineage-17.1 douglas tree).
- OTA assert: `douglas,KFDOWI`.
- No gyroscope: the permission XML and gyro sysfs init lines are removed.
  douglas uses a BMA253 accelerometer and a JSA1214 light sensor (handled by the kernel).
- Blobs: taken from the douglas stock Fire OS 5.6.5.9 dump and left unpinned.
  WMT loader/launcher and firmware come from mt8163/android_vendor_amazon_karnak lineage-18.1;
  the three firmware files differ from the versions giza pins, so they are unpinned too.

## To verify on the device

- [ ] Boots, display and touch (gt9xx firmware from the douglas dump)
- [ ] Wi-Fi and Bluetooth (WMT firmware version mismatch is the main risk)
- [ ] Audio, including speaker EQ (douglas 17.1 also shipped `vendor/smartvolume/douglas/*.csv`; not carried over yet)
- [ ] Both cameras (camera tuning `libcameracustom_douglas.so`)
- [ ] Accelerometer rotation and auto-brightness
- [ ] Charging and battery percentage
- [ ] Note: `douglas_defconfig` has `CONFIG_POWER_ON_OFF_LOOP_TEST=y`; check that it does not cause reboot loops.
