#
# Copyright (C) 2026 The Android Open Source Project
# Copyright (C) 2026 SebaUbuntu's TWRP device tree generator
#
# SPDX-License-Identifier: Apache-2.0
#

LOCAL_PATH := device/motorola/cuscoi
# A/B
AB_OTA_POSTINSTALL_CONFIG += \
    RUN_POSTINSTALL_system=true \
    POSTINSTALL_PATH_system=system/bin/otapreopt_script \
    FILESYSTEM_TYPE_system=ext4 \
    POSTINSTALL_OPTIONAL_system=true

# Boot control HAL
PRODUCT_PACKAGES += \
    android.hardware.boot@1.0-impl \
    android.hardware.boot@1.0-service

PRODUCT_PACKAGES += \
    bootctrl.parrot

PRODUCT_STATIC_BOOT_CONTROL_HAL := \
    bootctrl.parrot \
    libgptutils \
    libz \
    libcutils

PRODUCT_PACKAGES += \
    otapreopt_script \
    cppreopts.sh \
    update_engine \
    update_verifier \
    update_engine_sideload

# Temporarily disabled for splash-hang bisect (added after working 0925d70)
# PRODUCT_USE_DYNAMIC_PARTITIONS := true
# PRODUCT_PROPERTY_OVERRIDES += \
#     ro.virtual_ab.enabled=true
#
# TARGET_RECOVERY_DEVICE_MODULES += \
#     android.hardware.gatekeeper@1.0 \
#     android.hardware.keymaster@4.0 \
#     android.hardware.keymaster@4.1 \
#     android.hardware.security.keymint-V1-ndk_platform \
#     android.hardware.security.secureclock-V1-ndk_platform \
#     android.hardware.security.sharedsecret-V1-ndk_platform \
#     android.hidl.allocator@1.0 \
#     android.hidl.memory@1.0 \
#     libdmabufheap \
#     libhidlmemory \
#     libion \
#     libkeymaster_messages \
#     libxml2
#
# RECOVERY_LIBRARY_SOURCE_FILES += \
#     $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.gatekeeper@1.0.so \
#     $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.keymaster@4.0.so \
#     $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.keymaster@4.1.so \
#     $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.keymint-V1-ndk_platform.so \
#     $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.secureclock-V1-ndk_platform.so \
#     $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.sharedsecret-V1-ndk_platform.so \
#     $(TARGET_OUT_SHARED_LIBRARIES)/android.hidl.allocator@1.0.so \
#     $(TARGET_OUT_SHARED_LIBRARIES)/android.hidl.memory@1.0.so \
#     $(TARGET_OUT_SHARED_LIBRARIES)/libdmabufheap.so \
#     $(TARGET_OUT_SHARED_LIBRARIES)/libhidlmemory.so \
#     $(TARGET_OUT_SHARED_LIBRARIES)/libion.so \
#     $(TARGET_OUT_SHARED_LIBRARIES)/libkeymaster_messages.so \
#     $(TARGET_OUT_SHARED_LIBRARIES)/libxml2.so
