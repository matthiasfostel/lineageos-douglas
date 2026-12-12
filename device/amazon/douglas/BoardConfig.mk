#
# SPDX-FileCopyrightText: 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

DEVICE_PATH := device/amazon/douglas

# Bluetooth
BOARD_MTK_BT_CHIP := MTK_CONSYS_MT8163

# Bootloader
TARGET_BOOTLOADER_BOARD_NAME := douglas

# OTA
TARGET_OTA_ASSERT_DEVICE := douglas,KFDOWI

# HIDL
DEVICE_MANIFEST_FILE += $(DEVICE_PATH)/manifest_douglas.xml

# Kernel
TARGET_KERNEL_CONFIG := douglas_defconfig

# Partitions
BOARD_FLASH_BLOCK_SIZE := 131072
BOARD_BOOTIMAGE_PARTITION_SIZE := 16777216
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 17340416
BOARD_CACHEIMAGE_PARTITION_SIZE := 444596224
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 1692925952

# Properties
TARGET_VENDOR_PROP += $(DEVICE_PATH)/vendor.prop

# Wi-Fi
BOARD_WLAN_DEVICE := MediaTek
BOARD_MEDIATEK_COMBO_CHIP := mt66xx
BOARD_WPA_SUPPLICANT_PRIVATE_LIB := lib_driver_cmd_mt66xx
BOARD_HOSTAPD_PRIVATE_LIB := lib_driver_cmd_mt66xx
WIFI_DRIVER_FW_PATH_PARAM := "/dev/wmtWifi"
WIFI_DRIVER_FW_PATH_STA := "STA"
WIFI_DRIVER_FW_PATH_AP := "AP"
WIFI_DRIVER_FW_PATH_P2P := "P2P"
WIFI_DRIVER_STATE_CTRL_PARAM := "/dev/wmtWifi"
WIFI_DRIVER_STATE_ON := "1"
WIFI_DRIVER_STATE_OFF := "0"

# Inherit from mt8163-common
include device/amazon/mt8163-common/BoardConfigCommon.mk

# Inherit the proprietary files
include vendor/amazon/douglas/BoardConfigVendor.mk

# Build host: let MKE2FS_CONFIG reach the build steps (Android 11's mke2fs 1.45
# does not understand newer host /etc/mke2fs.conf features such as orphan_file).
BUILD_BROKEN_NINJA_USES_ENV_VARS += MKE2FS_CONFIG
