# LineageOS 18.1 for the Amazon Fire HD 8 2017 (`douglas`)

Build setup for an unofficial LineageOS 18.1 (Android 11) for the 7th-gen Fire HD 8 (`douglas`, MT8163).

It contains:

- `device/amazon/douglas/` – the device tree, adapted from the amazon-oss
  [giza](https://github.com/amazon-oss/android_device_amazon_giza) lineage-18.1 tree (Fire HD 8 2016, same SoC).
- `build-douglas.sh` – installs dependencies, syncs sources, gathers the proprietary files and builds.
- `local_manifests/zz_douglas_skip.xml` – skips one amazon-oss project that is no longer public and isn't used by douglas.

## Status

First build: 7 Dec 2026, flashed on a douglas tablet.

| Feature | Status |
| --- | --- |
| Boot, display, touch | Works |
| Wi-Fi | Works |
| Cameras | Work |
| Bluetooth | Not tested yet |
| Audio, mic | Not tested yet |
| Auto-rotate, auto-brightness | Not tested yet |
| Charging, battery | Not tested yet |
| Long-run stability | Not tested yet |

## Requirements

- An unlocked douglas tablet (amonet-douglas exploit) with TWRP.
- A Linux x86-64 build host with ≥ 300 GB free disk and ≥ 16 GB RAM (plus swap). Tested on Ubuntu 26.04, 8 cores, 30 GB RAM.

## Build

```bash
git clone https://github.com/matthiasfostel/lineageos-douglas
cd lineageos-douglas
./build-douglas.sh deps     # once; needs sudo
export PATH="$HOME/bin:$PATH"
./build-douglas.sh all      # sync (~83 GB), tree, vendor, full build
```

Steps can also be run one at a time: `sync`, `tree`, `vendor`, `kernel` (boot.img only), `build`.
The result is `~/android/lineage-18.1/out/target/product/douglas/lineage-18.1-<date>-UNOFFICIAL-douglas.zip`.

## Sources

| Part | Source |
| --- | --- |
| LineageOS | [LineageOS/android](https://github.com/LineageOS/android) `lineage-18.1` |
| Kernel (4.9), mt8163-common, HALs | [amazon-oss/local_manifests](https://github.com/amazon-oss/local_manifests) `lineage-18.1` |
| Device-specific blobs | [douglas Fire OS 5.6.5.9 dump](https://github.com/r0rt1z2-dumpyard/amazon_douglas_dump) |
| Wi-Fi/BT (WMT) loader and firmware | [mt8163/android_vendor_amazon_karnak](https://github.com/mt8163/android_vendor_amazon_karnak) `lineage-18.1` |
| Camera tuning logic | [amazon-oss/android_vendor_amazon_checkers](https://github.com/amazon-oss/android_vendor_amazon_checkers) `lineage-18.1` |

## Notes on newer Ubuntu hosts

`build-douglas.sh` handles these automatically:

- Renamed packages (`lz4`, `libxml2-16`, `libncurses-dev`, …) are picked by availability.
- Old host tools (prebuilt clang-3289846, llvm-tblgen) need `libncurses.so.5`; links to ncurses 6 are added inside the build's own library folders.
- Android 11's `mke2fs` 1.45 rejects the `orphan_file` feature in `/etc/mke2fs.conf`; a private copy without it is used via `MKE2FS_CONFIG`
  (allowed through by `BUILD_BROKEN_NINJA_USES_ENV_VARS` in `BoardConfig.mk`).

## License

The device tree is derived from LineageOS/amazon-oss sources under the Apache License 2.0 (see the SPDX headers in each file).
Proprietary blobs are not included in this repository; they are fetched at build time.
