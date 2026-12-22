# Kernel reference (sweet / sm6150)

Kernel **tidak** disertakan di repo ini. Repo ini hanya menyimpan referensi dan konfigurasi port.

## Sumber kernel yang dipakai (referensi)

- **Repo:** https://github.com/LineageOS/android_kernel_xiaomi_sm6150
- **Branch baseline Halium 13 / Android 13:** `lineage-20`
  - Commit: `749a9b6f6704202e61dea9981435107356db3cae` (2024-02-11)
  - Versi: Linux 4.14.328
- **Branch aktif (maintenance):** `lineage-23.2` / `lineage-24.0`
  - Commit: `e03e5ba22586be70673afb5d3c3f70510524e658` (2026-06-29)
- **Defconfig dasar:** `vendor/sdmsteppe-perf_defconfig`
- **Fragment device sweet:** `vendor/sweet.config`

## Kenapa repo ini

`android_kernel_xiaomi_sm6150` adalah kernel sm6150 resmi LineageOS yang dipakai oleh device sweet (Redmi Note 10 Pro). Repo ini aktif dirawat (branch 23.2/24.0 masih menerima update 2026). Untuk port Halium 13 dengan basis vendor MIUI 14 Android 13, branch `lineage-20` dipilih sebagai baseline karena paling dekat dengan baseline Android 13.

## Yang perlu dilakukan saat mulai build

1. Clone kernel di atas (branch `lineage-20` sebagai starting point).
2. Tambahkan fragment `halium.config` (lihat daftar di README utama).
3. Build dengan defconfig: `vendor/sdmsteppe-perf_defconfig vendor/sweet.config halium.config` (sesuaikan mekanisme merge defconfig dengan build tools).
4. Verifikasi opsi kritis: namespaces, cgroups, binderfs/ashmem, AppArmor, pstore/ramoops, ConfigFS USB gadget.
