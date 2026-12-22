# FLASH.md — Sweet (Halium 13 / UT 26.04 preview) — BELUM DIVERIFIKASI

> **Status:** image CI-first, **belum pernah dites di perangkat**. Jangan anggap ini prosedur yang sudah terbukti.
> Target milestone: Lomiri tampil, lalu 1 aplikasi terbuka tidak hitam.

## 0) Backup wajib (sebelum sentuh apa pun)

Minimal backup yang harus diambil user:

1. **Data user** (foto/chat/dokumen) — instalasi ini akan menghapus userdata.
2. **Backup partisi penting via TWRP/fastbootd** (jika ada TWRP):
   - `boot`, `dtbo`, `recovery` (jika ada), `vbmeta` (jika ada), `persist`, `metadata`.
3. **Backup image super / logical partitions** (paling aman untuk restore):
   - minimal: `super` (atau export logical: `system`, `system_ext`, `product`, `vendor`, `odm`).
4. **Simpan ROM fastboot MIUI yang sesuai region** untuk restore:
   - Basis target: **Indonesia `V14.0.x.TKFIDXM`** (contoh: `V14.0.2.0.TKFIDXM`).
   - Simpan juga fastboot ROM resmi full (bukan hanya recovery ROM) untuk jalur restore bersih.
5. Catat: status bootloader (unlocked), slot/tipe (sweet A-only), versi MIUI aktif.

> Jika backup super/logical tidak ada, restore masih bisa lewat MIUI fastboot ROM, tapi lebih lambat/lebih berisiko salah paket.

## 1) Keputusan dynamic partitions (menentukan cara flash/restore)

Sweet (`sm6150`, A-only, dynamic partitions/super) **tidak** punya partisi `system` fixed tradisional.

Keputusan yang dipakai:

- **`system.img` (Halium 13 Android GSI, android9plus, resmi UBports Jenkins)** diflash ke **logical partition `system` di dalam `super`** lewat **fastbootd**.
  - Alasan: ini sesuai model dynamic partitions (logical system) dan pola referensi Halium 13 (pipa menggunakan `systempart=/dev/mapper/system` untuk logical system). Vendor/odm/product/system_ext MIUI tetap di logical partition masing-masing.
- **`ubuntu.img` (rootfs UT 26.04 preview, resmi UBports CI rootfs)** diflash ke **partisi `userdata`** lewat **fastbootd** sebagai image.
  - Alasan: jalur paling eksplisit untuk image `rootfs.img` hasil `system-image-from-ota.sh`; bersih (fresh install). Konsekuensi: **seluruh userdata terhapus**.
- **`boot.img`** (halium-boot/kernel) diflash ke partisi **`boot`** lewat fastboot.
- **`dtbo.img`** (jika ada/dibutuhkan) diflash ke partisi **`dtbo`** lewat fastboot.
- **`systempart=/dev/mapper/system`** di-hardcode di cmdline boot image (A-only, nama logical = `system`, bukan `system_a`).

Partisi yang **disentuh** oleh prosedur ini:
- `system` (logical, di super) — diganti dengan Halium GSI
- `userdata` — diganti dengan image rootfs UT
- `boot` — diganti dengan halium boot image
- `dtbo` — diganti jika dtbo artifact tersedia / dipilih

Partisi yang **tidak boleh disentuh**: `vendor`, `odm`, `product`, `system_ext`, `persist`, `modem`, `bluetooth`, `dsp`, `xbl`, `abl`, `tz`, `devcfg`, `metadata` (kecuali kebutuhan khusus).

## 2) Prasyarat

- Bootloader unlocked.
- ADB + fastboot terpasang di PC.
- Firmware/vendor basis **MIUI 14 Android 13 TKFIDXM** sudah ada di perangkat (jangan campur vendor Android lain).
- Baterai cukup (>50%).
- File artifact dari CI: `boot.img`, `system.img`, `ubuntu.img` (atau `rootfs.img`), `dtbo.img` (opsional), `SHA256SUMS`.

Verifikasi checksum sebelum flash:

```bash
sha256sum -c SHA256SUMS
```

## 3) Urutan flash (persis)

> Semua perintah dijalankan dari folder artifact.

### A. Masuk fastboot
```bash
adb reboot bootloader
fastboot devices
```

### B. (Opsional tapi disarankan) pastikan fastbootd tersedia
```bash
fastboot reboot fastboot
fastboot devices
```
Sekarang device harus muncul di mode fastbootd.

### C. Flash logical system (Halium GSI) via fastbootd
```bash
fastboot flash system system.img
```
Jika gagal karena ukuran logical system kurang, **jangan paksa random resize** tanpa cek layout super; catat error lalu evaluasi. (Untuk sweet, logical system default MIUI biasanya cukup untuk GSI halium, tapi ini harus diverifikasi.)

### D. Flash rootfs UT ke userdata via fastbootd
```bash
fastboot flash userdata ubuntu.img
```
Ini akan mengganti userdata dengan image rootfs UT (data user hilang).

### E. Kembali ke bootloader untuk flash boot/dtbo
```bash
fastboot reboot bootloader
fastboot devices
```

### F. Flash boot (halium-boot)
```bash
fastboot flash boot boot.img
```

### G. Flash dtbo (hanya jika artifact dtbo ada/valid)
```bash
fastboot flash dtbo dtbo.img
```
Jika tidak ada dtbo dari build CI, gunakan dtbo dari MIUI/LOS yang cocok untuk sweet/TKFIDXM sebagai fallback sementara.

### H. Reboot
```bash
fastboot reboot
```

Boot pertama bisa lama. Jangan interrupt.

## 4) Jika bootloop / tidak tampil

- Jangan flash ulang acak.
- Ambil log jika bisa (recovery/adb/serial/pstore — perlu persiapan debug).
- Catat gejala: layar hitam, logo saja, reboot loop, getprop tidak muncul, dll.
- Untuk kembali aman: lakukan restore MIUI (bagian 5).

## 5) Restore balik ke MIUI TKFIDXM (jalur bersih)

Tujuan: kembali ke MIUI Indonesia Android 13 (`V14.0.x.TKFIDXM`) yang bersih.

### Opsi A (disarankan): Fastboot ROM resmi + MiFlash / fastboot script

1. Download fastboot ROM MIUI **sweet_id_global** `V14.0.x.TKFIDXM` (resmi).
2. Boot ke fastboot.
3. Jalankan MiFlash (Windows) dengan opsi **clean all** (bukan clean all and lock), atau gunakan script fastboot ROM yang sesuai.
4. Ini akan mengembalikan system/vendor/product/system_ext/boot/dtbo/super layout sesuai MIUI.
5. Reboot, setup, verifikasi MIUI normal.

### Opsi B: Manual fastboot (jika paham layout)

1. Boot ke fastboot/fastbootd sesuai kebutuhan image MIUI.
2. Flash image MIUI yang relevan (boot, dtbo, super / logical partitions, recovery, vbmeta jika ada) dari paket fastboot TKFIDXM.
3. `fastboot -w` / format userdata.
4. Reboot.

> **Penting:** jangan lock bootloader saat kondisi belum 100% stok MIUI cocok. Lock hanya jika sudah benar-benar kembali ke ROM resmi penuh.

## 6) Catatan risiko

- Ini port awal Halium 13: kemungkinan besar display/GPU/modem/audio/wifi belum stabil.
- `userdata` akan dihapus.
- `system` logical diganti GSI; restore butuh MIUI fastboot ROM atau backup super/logical.
- Jangan flash vbmeta/ABL/xbl dari sumber tidak cocok.
- Semua image ini adalah artifact CI untuk uji; verifikasi SHA256 dulu.
