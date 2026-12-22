# Ubuntu Touch (Halium 13) — Xiaomi Redmi Note 10 Pro / Pro Max (`sweet` / `sweetin`)

Fondasi / riset awal untuk port Ubuntu Touch **native Halium 13** ke **Xiaomi Redmi Note 10 Pro / Pro Max** (codename `sweet` / `sweetin`, Qualcomm SM7150-AC Snapdragon 732G).

> **Status: riset & fondasi saja. Belum ada build image, belum dites flash.**

## Target milestone (urutan)

1. **Lomiri tampil** (UI Ubuntu Touch boot ke graphical shell).
2. **Satu aplikasi terbuka dan tidak hitam** (rendering/GPU jalan cukup untuk 1 app).

Fungsi lain (telepon, kamera, sensor, dsb.) **bukan target tahap ini**.

## Basis firmware / vendor

- **Perangkat:** Xiaomi Redmi Note 10 Pro (Global) / Pro Max (India `sweetin`), codename `sweet`.
- **SoC:** Qualcomm SM7150-AC Snapdragon 732G (`sm6150` platform), GPU Adreno 618.
- **Basis vendor:** MIUI 14 Android 13 (firmware/vendor Android 13).
  - **Basis yang dicatat untuk port ini:** Indonesia `V14.0.x.TKFIDXM` (MIUI 14, Android 13) — sesuai perangkat target.
  - Referensi paket (Indonesia): `V14.0.2.0.TKFIDXM` (`miui_SWEETIDGlobal_V14.0.2.0.TKFIDXM_df828d33c5_13.0.zip`).
  - Varian region lain (Global/EEA/RU/TR/TW/India) juga Android 13 MIUI 14; lihat tabel "before install" di LineageOS wiki sweet.
- **Layer Halium:** Halium 13 (kompatibel dengan vendor Android 13).
- **Kernel:** Linux 4.14 (sm6150 vendor kernel).

Referensi firmware LineageOS: https://wiki.lineageos.org/devices/sweet/

## Pilihan kernel (riset)

| Item | Nilai |
|---|---|
| Repo | https://github.com/LineageOS/android_kernel_xiaomi_sm6150 |
| Branch baseline (Android 13) | `lineage-20` (HEAD: `749a9b6f67`, 2024-02-11, Linux 4.14.328) |
| Branch aktif (maintenance terbaru) | `lineage-23.2` / `lineage-24.0` (HEAD sama: `e03e5ba22586`, 2026-06-29) |
| Versi kernel (lineage-20) | 4.14.328 (SUBLEVEL 328, Makefile) |
| Defconfig | `vendor/sdmsteppe-perf_defconfig` + `vendor/sweet.config` (fragment) |
| Sumber device tree | `LineageOS/android_device_xiaomi_sweet` (lineage-20) + `LineageOS/android_device_xiaomi_sm6150-common` (lineage-20) |

**Alasan pilihan:** repo kernel sm6150 resmi LineageOS, masih aktif dirawat (branch 23.2/24.0 diperbarui 2026), mencakup `sweet` secara eksplisit (`vendor/sweet.config`). Untuk Halium 13 berbasis vendor Android 13 (MIUI 14), `lineage-20` adalah baseline paling dekat; branch yang lebih baru (23.x/24.0) bisa dipertimbangkan jika butuh patch/fix, dengan verifikasi kompatibilitas vendor Android 13.

## Referensi port Halium 13 (adaptation)

Dua referensi utama (keduanya Halium 13, Qualcomm, sudah jalan/aktif didokumentasikan):

1. **Xiaomi Pad 6 (`pipa`) — Halium 13, Ubuntu Touch 26.04** (Xiaomi + Qualcomm SM8250, paling relevan)
   - Port repo: https://github.com/thespider2/ubuntu-touch-xiaomi-pipa (branch `halium-13`)
   - Kernel: https://github.com/aymanrgab/linux-android-xiaomi-pipa (branch `droidian`)
   - Status: boot, display, touch, WiFi, BT, audio, camera, OpenStore, torch, battery, sensors working.
   - Kenapa relevan: struktur repo `halium-generic-adaptation-build-tools` (deviceinfo, overlay, ramdisk overlay, scripts), contoh deviceinfo Halium 13 nyata, pola overlay/systemd untuk bring-up.

2. **OnePlus 8T (`kebab`) — Halium 13, Ubuntu Touch 24.04-2.x** (Qualcomm SM8250, dokumentasi bring-up sangat detail)
   - Repo: https://github.com/oianmol/ubuntu-touch-oneplus-8t
   - Status: boots to Lomiri, GPU, touch, Wi-Fi, speaker audio, BT, sebagian sensor working; kamera/modem belum.
   - Kenapa relevan: catatan "Lessons" sangat detail (config kernel, AppArmor, binder, udev, Wi-Fi, bluebinder, ofono, waydroid) — berguna sebagai checklist debugging saat sweet mentok.

Referensi tambahan (konteks sweet/halium lama, bukan Halium 13): https://github.com/CraftParking/ubuntu-touch-sweetin (port UT lama untuk sweet/sweetin, berguna untuk fix device-specific seperti vibrator aw8624, notch/cutout, dll; bukan basis Halium 13).

## Struktur repo

Mengikuti pola `halium-generic-adaptation-build-tools` (lihat referensi pipa):

```
.
├── build.sh                    # wrapper: clone build tools + inject halium.config + build
├── deviceinfo                  # metadata device/halium/kernel/bootimg
├── overlay/                    # overlay minimal (udev rules kgsl/ion/drm/binder, Lomiri deviceinfo)
├── ramdisk-overlay/            # overlay initramfs (kosong, untuk nanti)
├── scripts/check-halium-config.sh
├── kernel/halium.config        # fragment config Halium (diverifikasi CI, PASS)
├── kernel/README.md
├── .github/workflows/build-ut-image.yml  # CI build boot.img + rootfs/system image + SHA256
├── .github/workflows/build-kernel.yml    # CI kernel-only (milestone 1)
├── FLASH.md                    # urutan flash + backup + restore MIUI TKFIDXM
└── README.md
```

## Catatan deviceinfo (dari device tree LineageOS 20)

- Boot header: v2, pagesize 4096, base 0x00000000.
- Kernel image: `Image.gz`, DTB in bootimg, DTBO separated.
- Partisi boot: 128 MiB; recovery: 128 MiB; dtbo: 32 MiB; super: 9126805504 (dynamic partitions).
- A-only (ada partisi recovery terpisah, bukan A/B virtual).
- Cmdline: basis sm6150-common + `systempart=/dev/mapper/system` (keputusan dynamic partitions, A-only).

## Keputusan layout (Milestone 2, TERKUNCI)

- **Super / dynamic partitions TIDAK DISENTUH.**
- **Hanya `boot.img` yang di-flash** (ke partisi `boot`).
- **Dua file image di userdata** (jalur initramfs-tools-halium `dynparts`):
  - `rootfs.img` — rootfs UT 26.04-1.x (`/data/rootfs.img`)
  - `android-rootfs.img` — Halium 13 GSI (`/data/android-rootfs.img`)
- Tidak ada flash logical `system`, tidak ada flash `userdata` sebagai image partisi, tidak ada `systempart=`.
- Bukti kode initramfs `dynparts` (`scripts/halium`): `identify_file_layout()` mendeteksi `/tmpmnt/rootfs.img` sebagai `file_layout="halium"`; `identify_android_image()` mendeteksi `/tmpmnt/android-rootfs.img` sebagai mode `rootfs`; mount loop dari `/tmpmnt/$ANDROID_IMAGE` saat `file_layout=="halium"`.
- Restore cepat: flash `boot` stok kembali; hapus dua file image dari `/data`.
- Detail urutan/backup/restore: lihat `FLASH.md`.

## Daftar config kernel Halium yang harus ditambah/dicek (sweet, 4.14)

Ini daftar awal untuk ditambahkan sebagai fragment config (mis. `halium.config`) saat mulai build kernel. Harus diverifikasi terhadap defconfig `vendor/sdmsteppe-perf_defconfig` + `vendor/sweet.config`.

### Wajib untuk Halium / LXC container
- `CONFIG_DEVTMPFS=y`
- `CONFIG_VT=y`
- `CONFIG_NAMESPACES=y`
- `CONFIG_NET_NS=y`
- `CONFIG_PID_NS=y`
- `CONFIG_IPC_NS=y`
- `CONFIG_UTS_NS=y`
- `CONFIG_CGROUPS=y`
- `CONFIG_CGROUP_CPUACCT=y`
- `CONFIG_CGROUP_DEVICE=y`
- `CONFIG_CGROUP_FREEZER=y`
- `CONFIG_CGROUP_SCHED=y`
- `CONFIG_CPUSETS=y`
- `CONFIG_MEMCG=y`
- `CONFIG_KEYS=y`
- `CONFIG_VETH=y`
- `CONFIG_BRIDGE=y`
- `CONFIG_BRIDGE_NETFILTER=y`
- `CONFIG_IP_NF_FILTER=y`
- `CONFIG_IP_NF_TARGET_MASQUERADE=y`
- `CONFIG_NETFILTER_XT_MATCH_ADDRTYPE=y`
- `CONFIG_NETFILTER_XT_MATCH_CONNTRACK=y`
- `CONFIG_NETFILTER_XT_MATCH_IPVS=y`
- `CONFIG_NETFILTER_XT_MARK=y`
- `CONFIG_NETFILTER_XT_TARGET_CHECKSUM=y` (dibutuhkan waydroid/net)
- `CONFIG_IP_NF_NAT=y`
- `CONFIG_NF_NAT=y`
- `CONFIG_POSIX_MQUEUE=y`

### Binder / ashmem (Android container)
- `CONFIG_ANDROID=y`
- `CONFIG_ANDROID_BINDER_IPC=y`
- `CONFIG_ANDROID_BINDERFS=y` (jika kernel 4.14 mendukung patch binderfs; kalau tidak, pakai binder nodes tradisional + mount)
- `CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"` (sesuaikan; tambah anbox-* jika target waydroid)
- `CONFIG_ASHMEM=y` (atau `CONFIG_ANDROID_BINDER_IPC` stack lama yang dipakai 4.14)
- `CONFIG_ION=y` / `CONFIG_ION_SYSTEM_HEAP=y` (vendor 4.14 biasanya sudah)

### Security / AppArmor (Ubuntu Touch userspace)
- `CONFIG_SECURITY_APPARMOR=y`
- `CONFIG_SECURITY_APPARMOR_BOOTPARAM_VALUE=1` (default on; penting — beberapa defconfig mematikan)
- `CONFIG_DEFAULT_SECURITY_APPARMOR=y` (atau set via cmdline `security=apparmor`)
- `CONFIG_SECURITY_SELINUX_BOOTPARAM=n` (opsional, hindari konflik default; vendor tetap pakai selinux)
- Catatan: Ubuntu Touch memakai AppArmor; Android container tetap butuh SELinux. Keduanya bisa koeksis (`CONFIG_SECURITY_SELINUX=y` tetap).

### pstore / ramoops (debug bootloop — sangat penting untuk milestone 1)
- `CONFIG_PSTORE=y`
- `CONFIG_PSTORE_CONSOLE=y`
- `CONFIG_PSTORE_RAM=y`
- `CONFIG_PSTORE_PMSG=y`

### USB gadget (adb/mtp/rndis via usb-moded/ConfigFS)
- `CONFIG_USB_CONFIGFS=y`
- `CONFIG_USB_CONFIGFS_RNDIS=y`
- `CONFIG_USB_CONFIGFS_MASS_STORAGE=y`
- `CONFIG_USB_CONFIGFS_F_FS=y`
- `CONFIG_USB_CONFIGFS_MTP=y` (atau FFS-based MTP)
- `CONFIG_USB_CONFIGFS_PTP=y`
- `CONFIG_USB_CONFIGFS_ACM=y`
- `CONFIG_USB_CONFIGFS_NCM=y`

### Lainnya yang sering dibutuhkan
- `CONFIG_SYSVIPC=y` (System V IPC; dipakai beberapa service)
- `CONFIG_TMPFS_XATTR=y`
- `CONFIG_TMPFS_POSIX_ACL=y`
- `CONFIG_SQUASHFS=y` / `CONFIG_SQUASHFS_XZ=y` (untuk rootfs/snap)
- `CONFIG_OVERLAY_FS=y` (jika belum)
- `CONFIG_TUN=y` (VPN/container networking)
- `CONFIG_FANOTIFY=y` / `CONFIG_INOTIFY_USER=y`

> **Catatan 4.14/sm6150:** Banyak opsi di atas mungkin sudah aktif di defconfig vendor. Langkah pertama saat mulai build adalah membuat `halium.config` fragment lalu verifikasi dengan `scripts/diffconfig` / cek `.config` hasil merge. Jangan asumsi; cek satu per satu.

## Langkah berikutnya (belum dilakukan)

1. Siapkan `halium.config` fragment berdasarkan daftar di atas, merge ke defconfig sweet, verifikasi.
2. Siapkan build environment `halium-generic-adaptation-build-tools` dan coba build `hybris-boot.img`/kernel saja (bukan rootfs).
3. Uji boot minimal sampai `dmesg`/pstore bisa dibaca (target: Lomiri tampil).
4. Debug rendering jika Lomiri tampil tapi app hitam (Adreno 618 / gralloc / HWC path).

## Batasan

- Tidak ada file image, tidak ada perintah flash, tidak ada build rootfs di tahap ini.
- `deviceinfo` adalah fondasi berdasarkan device tree LineageOS 20; angka offset/cmdline perlu diverifikasi ulang saat build.
