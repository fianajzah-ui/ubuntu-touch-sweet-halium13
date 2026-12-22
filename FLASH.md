# FLASH.md — Sweet (Halium 13 / UT 26.04 preview) — BELUM DIVERIFIKASI

> **Status:** image CI-first, **belum pernah dites di perangkat**. Jangan anggap ini prosedur yang sudah terbukti.
> Target milestone: Lomiri tampil, lalu 1 aplikasi terbuka tidak hitam.

## 0) Keputusan layout (TERKUNCI)

- **Super / dynamic partitions TIDAK DISENTUH sama sekali.**
- **Yang di-flash hanya `boot.img`** ke partisi `boot`.
- Rootfs UT dan Halium GSI **dua-duanya sebagai file image di userdata**:
  - `/data/rootfs.img`  (rootfs UT)
  - `/data/android-rootfs.img` (Halium GSI android rootfs)
- Tidak ada `fastboot flash system`, tidak ada `fastboot flash userdata`, tidak ada `fastbootd` untuk logical partition.

### Bukti dukungan initramfs-tools-halium (branch `dynparts`, `scripts/halium`)

Sumber: https://github.com/halium/initramfs-tools-halium/blob/dynparts/scripts/halium

- Mount userdata ke `/tmpmnt`: `mount -o discard,$OPTIONS $path /tmpmnt` (sekitar baris 612-616).
- Deteksi layout file image di userdata (`identify_file_layout`, baris 298-337):
  - jika ada `/tmpmnt/rootfs.img` -> `imagefile=/tmpmnt/rootfs.img`, `file_layout="halium"`
  - jika ada `/tmpmnt/ubuntu.img` -> `file_layout="legacy"`
- Deteksi Android image (`identify_android_image`, baris 96-111):
  - `[ -f /tmpmnt/android-rootfs.img ] && ANDROID_IMAGE_MODE="rootfs"` (baris 105)
  - `[ -f /tmpmnt/system.img ] && ANDROID_IMAGE_MODE="system"` (baris 104)
- Mount rootfs UT (baris 633-648): jika `file_layout` halium (image file, tanpa `systempart=`), `mount -o loop,rw $imagefile /halium-system` (baris 640-642).
- Mount Android image (baris 672-697): saat `file_layout="halium"` -> `mount -o loop,$MOUNT "/tmpmnt/$ANDROID_IMAGE" $MOUNT_LOCATION` (baris 682-686), dengan `$ANDROID_IMAGE=android-rootfs.img` untuk mode rootfs.
- `systempart=` cmdline hanya dipakai jika user memang ingin mount partisi system (baris 582-604); untuk jalur dua-file ini **tidak dipakai**.

Kesimpulan: jalur **dua file image di userdata** (`rootfs.img` + `android-rootfs.img`) **didukung** oleh initramfs dynparts.

## 1) Backup wajib (sebelum sentuh apa pun)

1. **Backup data user** (foto/chat/dokumen) — `/data` akan dipakai untuk menaruh image; risiko salah langkah tetap ada.
2. **Backup partisi boot** (wajib, minimal ini):
   ```bash
   # via TWRP: backup Boot; atau via adb/root:
   adb shell su -c "dd if=/dev/block/by-name/boot of=/sdcard/boot_stock.img"
   adb pull /sdcard/boot_stock.img
   ```
3. **Backup dtbo** (disarankan):
   ```bash
   adb shell su -c "dd if=/dev/block/by-name/dtbo of=/sdcard/dtbo_stock.img"
   ```
4. Simpan **fastboot ROM MIUI Indonesia `V14.0.x.TKFIDXM`** (contoh `V14.0.2.0.TKFIDXM`) untuk restore bersih.
5. Catat: bootloader unlocked, firmware/vendor aktif = MIUI 14 Android 13 TKFIDXM.

## 2) Artifact yang dipakai

Dari CI run (artifact `sweet-ut-flashable`), verifikasi dulu:
```bash
sha256sum -c SHA256SUMS
```

File yang dipakai:
- `boot.img` — **satu-satunya yang di-flash**
- `rootfs.img` — rootfs UT 26.04-1.x (file, ditaruh ke userdata)
- `android-rootfs.img` — Halium 13 GSI (file, ditaruh ke userdata)
- `dtbo.img` — opsional (hanya jika memang perlu; default jangan sentuh)

## 3) Urutan instalasi (persis)

> Prasyarat: TWRP/OrangeFox dengan adb berfungsi. Bootloader sudah unlocked. Firmware aktif = MIUI 14 Android 13 TKFIDXM.

### A. Format data / hapus enkripsi (WAJIB dicek)

Sweet (MIUI 14 A13) memakai **FBE (File-Based Encryption)**. Initramfs Halium (`dynparts`) me-mount userdata langsung sebagai ext4 ke `/tmpmnt` lalu mencari `/tmpmnt/rootfs.img` dan `/tmpmnt/android-rootfs.img` — **tidak ada dekripsi FBE**. Jadi userdata harus bisa dimount sebagai **ext4 biasa (unencrypted)**.

Langkah:
1. Boot ke TWRP.
2. **Wipe → Format Data** (ketik `yes`). Ini menghapus enkripsi dan memformat ulang userdata. (**Menghapus semua data user**.)
   - Jangan cuma "Wipe Data" biasa jika enkripsi masih aktif; gunakan **Format Data**.
   - **Penting:** Format Data TWRP **tidak selalu menghasilkan ext4**; tergantung recovery/device bisa memilih **f2fs**. Initramfs ini melakukan `e2fsck/resize2fs` dan mount ext4, jadi **filesystem harus ext4**.
3. Reboot ke TWRP lagi (atau mount ulang) supaya `/data` ter-mount.
4. **Verifikasi (jangan diskip, ini penentu):**
   ```bash
   adb shell mount | grep /data
   adb shell touch /data/.rwtest && adb shell rm /data/.rwtest && echo OK
   ```
   Pastikan tipe filesystem adalah **ext4**. Jika hasilnya `f2fs`, format ulang userdata sebagai ext4 (mis. dari TWRP: Wipe → Advanced Wipe → Data → Repair/Change File System → Change → **ext4**, atau gunakan `mkfs.ext4` pada partisi userdata di recovery) lalu mount ulang dan verifikasi lagi.

> Catatan: ini menyentuh isi userdata (format), **bukan** flash image userdata dan **bukan** menyentuh super/dynamic partition.

### B. Salin dua file image ke /data (userdata)

Dengan `/data` ter-mount di TWRP:
```bash
adb push rootfs.img /data/rootfs.img
adb push android-rootfs.img /data/android-rootfs.img
adb shell sync
adb shell ls -lh /data/rootfs.img /data/android-rootfs.img
adb shell sha256sum /data/rootfs.img /data/android-rootfs.img
```

Pastikan nama file **persis**: `rootfs.img` dan `android-rootfs.img` (sesuai yang dicari initramfs). Verifikasi ukuran/hash masuk akal.

### C. Flash hanya boot.img
```bash
adb reboot bootloader
fastboot devices
fastboot flash boot boot.img
fastboot reboot
```

**Jangan** jalankan `fastboot flash system ...`, `fastboot flash userdata <image> ...`, atau `fastboot reboot fastboot` untuk flash logical partition.

### D. Catatan vbmeta / AVB (jika boot ditolak verifikasi)

- Pola referensi **pipa (Halium 13)** tidak mencantumkan langkah disable-vbmeta terpisah di README/skrip flash-nya (hanya boot/dtbo/system). Artinya: **jangan flash vbmeta secara membabi buta**.
- Tapi sweet punya partisi `vbmeta` (A-only) dan custom `boot.img` bisa ditolak AVB/verity pada sebagian perangkat/state.
- **Jika** boot gagal karena verifikasi (mis. pesan verified boot / boot tidak lanjut setelah flash boot), gunakan vbmeta dari ROM MIUI TKFIDXM yang sama dan flash dengan verity/verification dimatikan:
  ```bash
  fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img
  ```
- Gunakan `vbmeta.img` dari paket fastboot **MIUI TKFIDXM** yang sesuai (jangan file acak). Jika tidak ada masalah boot, **tidak perlu** sentuh vbmeta.

### D. Boot pertama
- Boot pertama bisa lama (beberapa menit).
- Target milestone: Lomiri tampil, lalu 1 aplikasi terbuka tidak hitam.

## 4) Jika bootloop / tidak tampil

- Jangan flash partisi lain secara acak.
- Ambil log jika mungkin (pstore/ramoops, dmesg via recovery/adb, uart).
- Untuk rollback cepat: flash kembali `boot_stock.img` (bagian 5).

## 5) Restore / rollback

### Rollback cepat (kembali ke Android/MIUI, data userdata tetap selama tidak diformat)
```bash
fastboot flash boot boot_stock.img
fastboot reboot
```
Lalu (opsional) hapus file UT dari userdata via recovery/adb:
```bash
adb shell rm -f /data/rootfs.img /data/android-rootfs.img
```

### Restore bersih ke MIUI TKFIDXM
1. Flash boot/dtbo stok MIUI (atau full fastboot ROM).
2. Opsi bersih: jalankan fastboot ROM resmi **sweet_id_global V14.0.x.TKFIDXM** via MiFlash (opsi **clean all**, bukan lock) / script fastboot resmi.
3. `fastboot -w` / format data jika perlu.
4. Jangan lock bootloader sebelum ROM stok penuh normal.

## 6) Yang TIDAK disentuh

- `super` dan seluruh logical partitions (`system`, `system_ext`, `product`, `vendor`, `odm`) — **tidak disentuh**.
- `userdata` **tidak di-flash sebagai partisi image**; hanya diisi file `rootfs.img` + `android-rootfs.img` (isi filesystem diformat ext4 untuk FBE, bukan image-flash).
- `vbmeta` **default tidak disentuh** (ikuti pola pipa). Hanya jika AVB memblok boot custom: flash `vbmeta.img` dari MIUI TKFIDXM dengan `--disable-verity --disable-verification`.
- `abl`, `xbl`, `tz`, `modem`, `persist`, `metadata` — tidak disentuh.

## 7) Catatan

- Port Halium 13 awal: kemungkinan besar fungsi selain display dasar belum stabil.
- `dtbo` dari CI mungkin tidak diproduksi; jika display/touch bermasalah, coba dtbo dari MIUI/LOS yang cocok (setelah backup dtbo stok).
- Verifikasi SHA256 sebelum pakai.
