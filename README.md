# RedFox Recovery for Motorola Edge 50 Fusion (`cuscoi`)

## Current Build Status
- GitHub Actions workflow builds `recoveryimage` (`128M`), `OrangeFox-R12.0_1-Unofficial-cuscoi.img` and `.zip`.
- Current artifact uses a 4-byte `"stub"` placeholder in `device/motorola/cuscoi/prebuilt/kernel` for CI verification — **do not flash it before replacing the kernel**.

## How to Build a Bootable Recovery on Day 1
1. Dump stock `boot.img` / `vendor_boot.img` / `recovery.img` from your exact `cuscoi` firmware revision.
2. Extract the stock kernel `Image` (or `Image.gz`) and place it at `device/motorola/cuscoi/prebuilt/kernel`.
3. Remove the `"stub"` fallback in `.github/workflows/build.yml` and trigger `build.yml`.
4. Verify partition layout via `fastboot getvar all` before flashing to `recovery` (`recovery_a` / `recovery_b`).
