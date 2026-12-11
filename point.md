# Project Oblivion --- Catatan Proyek

> Dokumen ini menjadi catatan utama perkembangan, kondisi pengujian,
> masalah yang diketahui, dan pekerjaan berikutnya untuk Project
> Oblivion.

## 1. Gambaran Proyek

**Project Oblivion** adalah modul Android berbasis Magisk untuk
pengelolaan performa perangkat, dengan fokus pada gaming dan penggunaan
harian (*daily use*).

### Target perangkat

-   Platform utama: MediaTek.
-   Target kompatibilitas: berbagai chipset MediaTek, bukan hanya satu
    SoC.
-   Perangkat pengujian saat ini: MediaTek Helio G88 (MT6768).
-   Lingkungan root: Magisk dan turunannya yang kompatibel.
-   Sasaran penggunaan: gaming dan daily use.

> Kompatibilitas universal belum boleh dianggap selesai. Setiap chipset
> perlu diuji dan fitur harus menyesuaikan kemampuan kernel serta node
> yang tersedia pada perangkat.

## 2. Arsitektur Umum

Komponen utama proyek yang telah dibahas:

-   **Shell scripts** --- proses instalasi, inisialisasi, penerapan
    konfigurasi, dan pengelolaan layanan modul.
-   **`oblivd`** --- daemon native C untuk menjalankan pemantauan dan
    pengelolaan profil.
-   **`threadpinner`** --- komponen native untuk pengaturan
    afinitas/pinning thread.
-   **WebUI** --- antarmuka untuk melihat status dan mengubah
    pengaturan.
-   **Konfigurasi modul** --- menyimpan pilihan profil dan pengaturan
    pengguna.

Nama dan lokasi file aktual harus mengikuti source code terbaru di
repository. Jangan membuat file baru hanya berdasarkan asumsi struktur.

## 3. Status Pengujian Saat Ini

### Perangkat Helio G88

Berdasarkan hasil pemeriksaan perangkat yang pernah dilakukan:

-   Proses `oblivd` berhasil berjalan.
-   Daemon berjalan sebagai root dengan parent process PID 1.
-   File PID dan lock daemon ditemukan di direktori data Project
    Oblivion.
-   Binary daemon ditemukan pada direktori `bin` modul dan memiliki izin
    eksekusi.
-   Log daemon mengenali SoC `mt6768`.
-   Log menunjukkan perpindahan profil `balance` dan `performance`.

Contoh informasi yang pernah tercatat:

``` text
Project Oblivion v2.1-alpha2 | SoC: mt6768
[oblivd] gamelist dimuat: 2 game
[oblivd] profil: - -> balance
[oblivd] profil: balance -> performance
```

**Kesimpulan:** daemon dasar telah berhasil dijalankan pada perangkat
uji. Hal ini belum membuktikan seluruh fitur bekerja benar atau modul
aman untuk semua chipset.

## 4. Masalah yang Diketahui

### 4.1 Tes instance daemon kedua gagal

Log GitHub Actions terakhir menunjukkan sebagian besar tes berhasil,
tetapi tes berikut gagal:

``` text
GAGAL - instance kedua jalan
ADA TES GAGAL
make: *** [Makefile:18: test] Error 1
```

Tes lain yang tercatat berhasil meliputi:

-   Inisialisasi daemon.
-   Pemilihan profil balance saat tidak ada game.
-   Deteksi game dan perpindahan ke gaming.
-   Pinning berkala saat gaming.
-   Kembali ke balance setelah game ditutup.
-   Penerapan perubahan konfigurasi.
-   Mode manual performance.
-   Powersave saat layar mati.
-   Tetap berjalan tanpa cgroup `top-app`.
-   Penghentian bersih saat menerima `SIGTERM`.

**Status:** belum terselesaikan. Perlu memeriksa implementasi lock di
daemon, argumen saat daemon dijalankan, direktori konfigurasi/lock yang
dipakai tes, dan cara test harness menjalankan instance kedua. Jangan
mengubah mekanisme lock sebelum penyebab kegagalan teridentifikasi.

### 4.2 Status PID pada WebUI

Status PID di WebUI pernah dilaporkan tidak tampil dengan benar.

Pemeriksaan perangkat menunjukkan daemon benar-benar berjalan dan file
PID tersedia. Karena itu, masalah kemungkinan berada pada cara WebUI
mencari atau membaca proses/PID, tetapi penyebab pastinya harus
dikonfirmasi dari source terbaru.

**Target perbaikan:**

-   Ambil PID dari sumber status daemon yang konsisten.
-   Validasi PID sebelum menampilkan status aktif.
-   Tampilkan status yang jelas jika daemon tidak berjalan atau PID
    tidak valid.
-   Hindari mengandalkan pencarian proses yang mencocokkan nama/path
    service yang berbeda dari proses daemon sebenarnya.

### 4.3 Informasi mode tidak mengikuti pilihan manual

WebUI pernah tetap menampilkan status `standby` meskipun profil manual
telah diubah ke `performance`.

**Target perbaikan:**

-   Pisahkan status daemon, mode operasi, dan profil performa.
-   Tampilkan profil aktif berdasarkan konfigurasi/status yang
    benar-benar diterapkan daemon.
-   Pastikan perubahan manual langsung memperbarui tampilan.
-   Jangan menampilkan `performance` sebagai aktif jika penerapannya
    gagal.

### 4.4 Responsivitas dan perilaku menu WebUI

Perbaikan antarmuka yang diminta:

-   UI lebih responsif pada berbagai ukuran layar.
-   Layout otomatis menyesuaikan resolusi dan ukuran viewport.
-   Area klik menu lebih mudah digunakan.
-   Menu/panel dapat ditutup dengan klik atau tap di area luar menu.
-   Tetap mendukung penggunaan layar sentuh.

**Status:** permintaan perbaikan tercatat; implementasi harus
diverifikasi pada source dan perangkat.

### 4.5 Update status (11 Desember 2026)

-   **NDK:** pemilik melaporkan build NDK sudah berjalan. Log run yang
    berhasil belum diperiksa.
-   **4.1:** karena workflow menjalankan `make test` sebelum NDK, tes
    instance kedua kemungkinan sudah lulus (kecuali workflow diubah).
    Penyebab yang ditemukan: `/proc/<pid>/cmdline` hanya dibaca 63 byte,
    path di runner 64. Fix: pakai `/proc/<pid>/comm`. Teruji di host.
-   **4.2--4.4:** source `v2.1-alpha4` yang diperiksa sudah berisi
    `pidof oblivd`, `active_profile`, scrim untuk menutup dropdown, dan
    layout `dvh`/safe-area. Belum diverifikasi di perangkat, dan repo
    terbaru mungkin sudah berbeda.
-   **WebUI masih memuat `kernelsu` dari https://esm.run:** gagal jika
    offline, dan script dari internet bisa menjalankan perintah root.
    Bundel lokal.
-   Yang masuk zip modul adalah `module/`; `webroot/` dan `lib/` di root
    repo adalah salinan lama.

## 5. Prioritas Pengerjaan

Urutan kerja yang disarankan:

1.  Periksa source terbaru, khususnya `daemon/oblivd.c`,
    `tests/test_oblivd.sh`, dan `Makefile`.
2.  Reproduksi dan perbaiki kegagalan tes instance daemon kedua.
3.  Jalankan ulang seluruh tes dan pastikan hasilnya konsisten.
4.  Audit pembacaan PID dan status daemon pada WebUI.
5.  Perbaiki sinkronisasi tampilan profil manual dengan status daemon.
6.  Perbaiki perilaku menu, responsivitas, dan penyesuaian viewport.
7.  Uji instalasi, boot, pergantian profil, deteksi game, layar mati,
    dan uninstall pada perangkat uji.
8.  Lakukan pengujian bertahap pada chipset MediaTek lain sebelum
    mengklaim kompatibilitas universal.

## 6. Aturan Keamanan dan Kompatibilitas

-   Jangan mengasumsikan semua chipset MediaTek memiliki nama node,
    governor, frekuensi, atau konfigurasi kernel yang sama.
-   Periksa keberadaan dan izin akses node sebelum menulis nilai.
-   Simpan nilai awal jika fitur mengubah parameter kernel dan pulihkan
    bila diperlukan.
-   Hindari memaksa frekuensi CPU/GPU atau parameter kernel yang tidak
    didukung perangkat.
-   Sediakan fallback jika suatu fitur tidak tersedia.
-   Hindari loop polling yang terlalu rapat dan penggunaan CPU
    berlebihan.
-   Pastikan daemon dapat dihentikan dengan bersih.
-   Jangan menganggap tes CI yang lulus sebagai pengganti pengujian pada
    perangkat fisik.
-   Jangan menginstal build yang belum diverifikasi pada perangkat utama
    hanya untuk menguji perbaikan UI.

## 7. Informasi Repository dan Pengembangan

Repository GitHub yang digunakan:

-   https://github.com/Em-3em/Project-oblivion

Commit yang tercantum pada log CI terakhir yang diperiksa:

``` text
99b52d7ce424757d3100f91a1f5d2c10336931bd
```

Catatan: commit tersebut adalah identitas commit pada log pengujian yang
diperiksa, bukan jaminan bahwa repository saat ini masih berada pada
commit tersebut.

## 8. Kriteria Selesai

Satu perbaikan dianggap selesai jika:

-   Source code telah diperiksa dan perubahan sesuai penyebab masalah.
-   Build berhasil tanpa error.
-   Seluruh tes otomatis lulus, termasuk tes instance daemon kedua.
-   Log tidak menunjukkan error baru.
-   Status WebUI sesuai kondisi daemon dan profil yang benar-benar
    aktif.
-   UI dapat digunakan pada beberapa ukuran layar dan melalui sentuhan.
-   Fitur yang tidak didukung perangkat ditangani dengan aman.
-   Hasil diuji pada perangkat fisik, bukan hanya melalui CI.

------------------------------------------------------------------------

## 9. Catatan Pembaruan

Tambahkan catatan setiap kali ada perubahan penting:

  -----------------------------------------------------------------------
  Tanggal                 Perubahan / Temuan      Status
  ----------------------- ----------------------- -----------------------
  2026-12-11              Daemon terdeteksi       Terverifikasi pada
                          berjalan pada Helio G88 perangkat uji
                          / MT6768.               

  2026-12-11              Tes CI gagal pada       Perlu investigasi
                          pengujian instance      
                          daemon kedua.           

  2026-12-11              Perbaikan status PID,   Menunggu pemeriksaan
                          mode manual, dan        source
                          responsivitas WebUI     
                          dicatat sebagai         
                          pekerjaan berikutnya.   
  -----------------------------------------------------------------------

## 10. Keputusan Pemilik

-   Arsitektur: shell + daemon C kecil (sebelumnya sempat memilih fork
    Encore).
-   Dipakai harian, saat gaming performa mentok. Opsi matikan thermal: ya.
-   Tanpa fast charge, APK, overlay, FPS, crosshair, garis bantu.
-   Vulkan (SkiaVK) boleh, default SkiaGL. ANGLE tidak dipakai.
-   Anti-bootloop dibuang. Pin thread harus jalan di semua susunan core
    MediaTek.

## 11. Roadmap Fitur (belum selesai)

-   [ ] Gabung profil CPU/GPU/DDR/IO/network/ZRAM (Encore, Raco, Oblivion).
-   [ ] Setting per-game, ikut Battery Saver, device mitigation.
-   [ ] Opsi thermal + failsafe (usulan: pulih jika baterai >= 48 C atau
    CPU >= 95 C; belum disetujui eksplisit).
-   [ ] Pilihan renderer SkiaGL/SkiaVK dan downscale per-game.
-   [ ] ThreadPinner diuji di perangkat (baru diuji dengan sysfs palsu).
-   [ ] Lisensi: Raco GPL v3, Encore Apache 2.0. Ada fungsi bertanda
    "Adaptasi Project Raco"; bereskan LICENSE sebelum modul disebar.

Referensi: https://github.com/Rem01Gaming/encore dan
https://github.com/LoggingNewMemory/Project-Raco

## 12. Update: CI Lulus (11 Desember 2026)

-   Commit `03884f4` (fix `/proc/<pid>/comm`) sudah di repo.
-   GitHub Actions run 4: **sukses** (tes host, build NDK, packaging).
    Bagian 4.1 selesai.
-   Belum diverifikasi: flash artifact dan uji di Helio G88 (status PID,
    mode manual, profil Auto saat main game, tutup dropdown, tata letak).
-   Berikutnya: uji device, lalu bundel `kernelsu` lokal (ganti esm.run).

## 12. Update v2.1-alpha5 (11 Desember 2026)

Basis: commit `03884f4` (Actions Run #4 sukses; belum dites di HP menurut catatan ini).
Bagian ini menggantikan status lama di atas jika bertentangan.

### Selesai di kode, lulus tes host, BELUM dites di HP
-   [x] Opsi matikan thermal saat gaming (`lib/thermal.sh`, default OFF).
    Menghentikan service thermal non-HAL, PPM_POLICY_THERMAL, override
    thermalservice. Thermal zone kernel dan proteksi charger tidak disentuh.
-   [x] Failsafe: pulih jika baterai >= 48 C (maks 50) atau CPU >= 95 C,
    jika sensor tidak terbaca (tidak jadi dimatikan), atau `oblivd` mati.
-   [x] Renderer `skiagl` (default) / `skiavk` / `system`.
-   [x] Opsi TCP BBR saat gaming (`lib/extras.sh`, default OFF).
-   [x] Path DDR `/sys/kernel/helio-dvfsrc/...` ditambahkan.
-   [x] `kernelsu.js` dibundel lokal (tidak lagi dari esm.run).
-   [x] `oblivion_util set` memvalidasi key/value.
-   [x] Toggle WebUI thermal, BBR, dan dropdown renderer (belum dilihat di HP).
-   [x] `tests/test_modules.sh` masuk `make test`.

### Belum dikerjakan
1.  Setting per-game (lite, DND, thermal) + WebUI-nya.
2.  Ikut Battery Saver (daemon C).
3.  Downscale resolusi per-game (sintaks `cmd game` beda tiap versi Android).
4.  Device mitigation, FPSGO/CCI/power mode tambahan, backup-restore semua node.
5.  Konflik PPM HARD_USER_LIMIT, audit `system.prop`, LICENSE.

### Yang perlu dicek di HP (Helio G88)
-   `daemon.log` baris `[THERMAL]` saat toggle ON dan game dibuka.
-   `getprop | grep thermal` saat bermain: service jadi `stopped`, lalu
    `running` lagi setelah keluar game.
-   WebUI terbuka tanpa internet.


## 13. Integrasi Alpha5 + Castle Oblivion UI (11 Desember 2026)

Source alpha5 dari pemilik sudah diterima sebagai `oblivion-alpha5-update.zip`.
Arsip tersebut berisi file pembaruan alpha5 (18 file), bukan seluruh repository:
beberapa file fondasi seperti daemon C, `style.css`, `core.sh`, dan skrip
packaging tidak ikut diarsip. Untuk membuat snapshot kerja yang utuh, file
alpha5 ditumpangkan ke baseline repository yang sebelumnya tersedia; file
baseline yang tidak ada di arsip dipertahankan. Ini bukan klaim bahwa seluruh
isi cocok dengan commit upstream yang belum di-push.

### Integrasi UI
- [x] Operation Mode diganti menjadi stack kartu memori Castle Oblivion.
- [x] Kartu bisa dipilih dengan tap, swipe/drag, tombol navigasi, dan keyboard.
- [x] CardSwap tetap memakai jalur konfigurasi `mode-select` / `setConfigValue`
      yang sudah ada.
- [x] LiquidToggle memperkaya switch native tanpa mengganti checkbox sebagai
      sumber nilai atau menambah runtime framework.
- [x] Fitur alpha5 thermal, BBR, renderer, DDR, dan `kernelsu.js` lokal
      dipertahankan dari arsip alpha5.
- [x] CSS baseline dipertahankan karena `assets/style.css` tidak disertakan
      dalam arsip pembaruan alpha5.

### Verifikasi snapshot gabungan
- `node --check` untuk `script.js`, `card-swap.js`, dan `liquid-toggle.js`: lulus.
- `make test`: lulus (daemon, threadpinner, thermal, renderer, dan BBR).
- Belum diuji pada Android fisik.
- Output adalah source snapshot, bukan ZIP flashable. `scripts/package.sh`
  memerlukan empat binary Android (oblivd dan threadpinner untuk arm64/arm32);
  binary tersebut tidak disertakan dalam arsip alpha5.

### Catatan sumber
Versi pada `module/module.prop` adalah `v2.1-alpha5` / versionCode `205`.
Daftar fitur alpha5 dan item roadmap di atas mengikuti `point.md` yang
diunggah bersama source; item roadmap yang belum dikerjakan tidak dianggap
sudah terimplementasi.
