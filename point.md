# point.md - Catatan Progres Project Oblivion

Terakhir diupdate: 11 Desember 2026 (revisi 4: implementasi kode Fase 2 ThreadPinner; NDK/device belum dites)
Repo pemilik: https://github.com/Em-3em/Project-oblivion (pemilik push sendiri; Claude tidak punya akses repo)

## Cara lanjut di akun lain
Upload file ini + `Project-oblivion-fase2-source.zip` (kode terbaru), lalu kirim:

> Baca point.md, lanjutkan dari bagian "Langkah berikutnya". Update point.md setiap selesai satu tahap dan kasih file-nya.

Zip Oblivion v2.0 asli tidak diperlukan lagi (kodenya sudah ada di folder `module/`).
Zip Encore 5.2.2 (rilis jadi, bukan source) hanya perlu kalau mau merujuk script profil / WebUI-nya lagi.
Jangan lupa: update point.md sebelum token habis, dan kasih file zip kode terbaru setiap selesai tahap.

## Tujuan (dari pemilik)
- Modul mirip Encore Tweaks + Project Raco, basisnya Project Oblivion.
- Semua fitur Raco dan Encore masuk, disatukan dengan fitur Oblivion (lock frekuensi RAM, task berat ke big-core, dll.), lalu dioptimalkan.
- Bisa jalan di semua chipset MediaTek.
- Semua progres dicatat di point.md.

## Status
- [x] Bedah Oblivion, Encore, Raco
- [x] Arsitektur: **B (shell + daemon C kecil)** (sebelumnya C/fork Encore, diganti pemilik)
- [ ] Desain disetujui pemilik (pemilik bilang "gas" dan lanjut; tiga pertanyaan kecil di bawah masih default)
- [x] **Fase 1 (kode): kerangka modul + daemon `oblivd` + workflow Actions + packaging**
  - [x] daemon `oblivd` (C): lulus tes host dengan filesystem palsu (3x berturut-turut)
  - [x] semua script lulus `sh -n`
  - [ ] **build NDK di GitHub Actions: BELUM PERNAH DIJALANKAN** (tidak bisa dites di lingkungan Claude)
  - [ ] **instalasi + jalan di device: BELUM DITES**
- [x] Fase 2 (kode): ThreadPinner C + enam tes topologi sysfs palsu
  - [ ] Build NDK arm64/arm32: belum dites; tunggu GitHub Actions
  - [ ] Tes runtime affinity/thread sampling di perangkat asli: belum dites
- [ ] Fase 3: gabung profil CPU/GPU/DDR/IO/network/ZRAM (script shell, rujukan Encore + Raco + Oblivion)
- [ ] Fase 4: opsi thermal + failsafe
- [ ] Fase 5: renderer (SkiaGL/SkiaVK) + downscale per-game
- [ ] Fase 6: WebUI (dibundel lokal, tanpa esm.run)
- [ ] Fase 7: test di device asli

## Keputusan pemilik
- Opsi B (shell + daemon C). Dipakai harian, tapi saat gaming performa mentok.
- Opsi matikan thermal: ya.
- Tanpa fast charge (dibuang).
- Tanpa APK aplikasi, cukup WebUI. Tanpa overlay, FPS, crosshair, garis bantu, dll.
- Vulkan boleh ditambahkan (SkiaVK, opt-in). ANGLE tidak dipakai.
- Anti-bootloop boleh dihapus (SUDAH dihapus).
- Pin thread berat harus jalan di semua susunan core MediaTek.
- Pemilik push sendiri ke GitHub (repo di atas).

## Isi repo sekarang
```
.github/workflows/build.yml   tes host -> build NDK arm64+arm32 -> zip -> artifact (+Release kalau tag v*)
daemon/oblivd.c               daemon C
daemon/threadpinner.c        ThreadPinner C (Fase 2)
module/                       isi modul (jadi isi zip flash)
  apply.sh                    satu-satunya pintu tulis node kernel (init|config|profile|pin|scan)
  service.sh                  tunggu boot, jalankan bin/oblivd
  customize.sh                installer; pilih binary sesuai $ARCH
  lib/*.sh                    core, cpu_gpu, ram_io, display_touch, game_engine, profile
  system/bin/oblivion_util    CLI untuk WebUI
  webroot/                    WebUI lama Oblivion (belum diubah, kecuali CRLF->LF)
scripts/package.sh            rakit zip (oblivd + ThreadPinner, arm64+arm32 + module/)
tests/test_oblivd.sh          tes daemon dengan filesystem palsu
tests/test_threadpinner.sh    enam tes topologi CPU palsu
Makefile                      make (host), make test, make CC=<ndk-clang> OUT=...
```

## Cara kerja Fase 1
- `service.sh` -> `bin/oblivd --moddir ... --conf-dir /data/adb/project_oblivion`.
- `oblivd` jalan tiap 2 detik: baca `config.prop` (mode), `gamelist.txt`, status layar, game di depan.
- Game di depan: baca `/dev/cpuctl/top-app/cgroup.procs` (cadangan: `/dev/cpuset/top-app/cgroup.procs`, `/dev/stune/top-app/cgroup.procs`, `.../tasks`), ambil nama paket dari `/proc/<pid>/cmdline` (sufiks `:proses` dibuang), cocokkan dengan gamelist. Kalau tidak ada file cgroup sama sekali: cadangan `dumpsys window` tiap 6 detik.
- Layar: `/sys/class/leds/lcd-backlight/brightness` atau `/sys/class/backlight/*/brightness`; kalau tidak ada: `dumpsys power` tiap 5 detik.
- Target profil: layar mati -> powersave (mode auto) / mode manual; mode manual -> itu; mode auto -> gaming kalau ada game, selain itu balance. Keluar dari gaming butuh 2 tick berturut-turut tanpa game (debounce).
- Saat berubah memanggil `apply.sh profile <nama> [pkg]`. Saat gaming memanggil `apply.sh pin <pkg>` tiap 8 detik; fungsi shell menjalankan helper C `system/bin/oblivion_threadpinner`.
- `config.prop` berubah -> `apply.sh config` (ZRAM + warna) lalu profil diterapkan ulang. `packages.list` berubah -> `apply.sh scan`.
- Hasil deteksi hardware (SoC, BIG_MASK, MAX_GPU_KHZ) di-cache di `hw.cache`, dibuat ulang tiap boot oleh `apply.sh init`.
- Pidfile `/data/adb/project_oblivion/oblivd.pid` mencegah dua daemon jalan bersamaan.

## Yang BELUM terbukti (jangan klaim sudah jalan)
1. Build NDK di Actions (nama toolchain `aarch64-linux-android24-clang` / `armv7a-linux-androideabi24-clang`, variabel `ANDROID_NDK_LATEST_HOME`): kalau gagal, kirim log error.
2. Path cgroup top-app dan path backlight berbeda antar ROM/kernel; di device mana pun bisa meleset. Kalau deteksi game tidak jalan, lihat `/data/adb/project_oblivion/daemon.log` (daemon mencatat perubahan profil) dan kirim output `ls /dev/cpuctl/top-app /dev/cpuset/top-app` serta `cat /sys/class/leds/lcd-backlight/brightness`.
3. Apakah game yang sedang tampil memang selalu masuk cgroup top-app (dugaan: ya, tapi launcher/SystemUI juga bisa ada di sana; itu aman karena yang dicocokkan hanya gamelist).
4. Penggunaan baterai daemon saat idle (polling 2 detik, murah, tapi belum diukur).
5. Semua `lib/*.sh` hanya dites sintaks, belum dijalankan di device.
6. Warna layar (SurfaceFlinger 1015), `service call` dll: kode lama Oblivion, belum diverifikasi.
7. ThreadPinner: pemetaan CPU part ARM (A53/A35/A55/A510/A520 sebagai little) + fallback frekuensi untuk core yang CPU part-nya tidak terbaca; batas bitmap saat ini 64 CPU (lebih dari cukup untuk MTK ponsel).
8. Tes enam layout hanya memverifikasi hasil klasifikasi/mask topologi. Penulisan `sched_setaffinity()` dan sampling thread nyata tetap perlu dites di Android. Helper menunggu sampel sekitar 1,2 detik per PID.

## Fase 2 - implementasi ThreadPinner (11 Des 2026)
- File baru `daemon/threadpinner.c`, dibuild sebagai `oblivion_threadpinner` untuk arm64-v8a dan armeabi-v7a bersama `oblivd`.
- Installer memilih ABI yang sama dengan daemon, menyalin helper ke `system/bin/oblivion_threadpinner`, lalu memberi permission executable.
- `game_engine.sh` tidak lagi memakai `taskset` dengan `BIG_MASK` tebakan. Ia memanggil helper C untuk PID game yang ditemukan `pidof`.
- Topologi dibaca dari `cpufreq/policy*/related_cpus` (fallback `affected_cpus`/per-CPU cpufreq), difilter dengan `/sys/devices/system/cpu/online`.
- CPU part ARM dipakai untuk mengenali little; core unknown dapat memakai frekuensi sebagai fallback. Topologi homogen atau tidak diketahui tidak dipaksa pin.
- Main/render diarahkan ke cluster tercepat (jika prime hanya 1 core, gabung dengan cluster kedua). Worker diarahkan ke seluruh core performa; jika core performa <=2, worker dibiarkan bebas.
- Thread harus cocok nama engine (Unity/Unreal/Cocos/Godot) DAN punya aktivitas CPU di atas ambang selama sampel ~1,2 detik. `/proc/<pid>/task/<tid>/stat` diparse setelah tanda `)` terakhir.
- Mask dipotong dengan `Cpus_allowed_list`; `sched_setaffinity()` hanya dipanggil untuk thread terpilih.
- Tes host: `make test` lulus untuk daemon dan enam topologi: 8 setara, 4+4, 6+2, 4+3+1, 1+3+4, all-big. `sh -n` seluruh script lulus. Smoke test packager lulus dengan binary dummy (hanya menguji struktur zip, bukan ABI).
- **Belum dites:** build Android NDK, instalasi Magisk/KernelSU, permission affinity, sampling pada game nyata, dan dampak FPS/baterai. Build lokal yang dijalankan di sini adalah host Linux.

## Desain (usulan)

### Thermal
- Mode harian: thermal normal.
- Mode Brutal (per-game, opt-in): matikan throttling thermal, kembali normal saat keluar game.
- Failsafe (usulan Claude): thermal dinyalakan lagi kalau baterai >=48 C atau CPU >=95 C. Batas bisa diatur.
- Tidak memalsukan sensor suhu dan tidak menghapus file config thermal vendor.

### ThreadPinner (Fase 2, C)
- Baca `cpufreq/policy*` (core per cluster + frekuensi maks). Core little dikenali dari CPU part di `/proc/cpuinfo` (A53/A55/A510/A520), cadangan: frekuensi.
- Himpunan "performa" = semua core non-little. Chip yang semua corenya little (mis. 8x A53) pakai frekuensi. Semua core setara = tidak di-pin.
- Thread utama/render: cluster tercepat kalau isinya >=2 core; kalau prime cuma 1 (4+3+1, 1+3+4): prime + big.
- Worker: semua core performa. Kalau core performa cuma 2 (6+2): worker dibiarkan bebas supaya tidak berebut.
- Thread berat dipilih dari nama (Unity/Unreal/Cocos/Godot) DAN pemakaian CPU 1-2 detik terakhir, dicek ulang berkala.
- Parsing `/proc/<pid>/task/<tid>/stat` benar (field setelah tanda `)` terakhir).
- Hanya pakai core yang online dan diizinkan cpuset.
- Wajib diuji dengan sysfs palsu: 8 setara, 4+4, 6+2, 4+3+1, 1+3+4, all-big.
- Saat ini `lib/core.sh` memakai tebakan frekuensi tengah (min+max)/2 untuk `BIG_MASK`; ThreadPinner menggantikannya.

### Renderer (Fase 5)
- Pilihan `skiagl` (default) atau `skiavk` lewat `debug.hwui.renderer`, bisa diganti dari WebUI.
- Hanya mengubah renderer UI Android (HWUI), berlaku untuk app yang di-restart sesudahnya. Game Vulkan/OpenGL (Unity, Unreal, dll.) memilih API sendiri; opsi ini tidak memaksa game. Untuk game Vulkan yang membantu adalah tweak CPU/GPU/thread.
- SkiaVK bisa glitch/crash di sebagian device: opt-in, ada tombol kembali ke skiagl, jangan default sebelum dites.
- Downscale resolusi per-game (cmd game) tetap dimasukkan.

### Dibuang
Anti-bootloop (sudah dihapus: `post-fs-data.sh`, boot_count, in_flight), fast charge (Kobo), overlay/crosshair/FPS/garis bantu/screenshot/APK Raco, ANGLE.
Cadangan kalau bootloop: safe mode Magisk/KernelSU/APatch (matikan semua modul).

## Sumber
- Oblivion v2.0 (basis kode, sudah dipindah ke `module/`)
- Encore 5.2.2: https://github.com/Rem01Gaming/encore (commit 63c2ec5), rujukan script profil dan WebUI. Zip yang dipegang pemilik adalah rilis jadi (ada `libs/*/encored`, tanpa source).
- Raco 8.0: https://github.com/LoggingNewMemory/Project-Raco (commit 1c9e68e)

## Lisensi (WAJIB dibereskan sebelum dibagikan)
- Encore = Apache 2.0, Raco = GPL v3.
- **Temuan baru:** beberapa fungsi di `module/lib/` (ram_io.sh ZRAM/VM-IO, display_touch.sh touch) bertanda komentar "Adaptasi Project Raco". Kalau itu memang salinan/turunan kode Raco, modul yang disebar harus GPL v3, source dibuka, copyright asli disertakan. Belum ada file LICENSE di repo; keputusan menunggu pemilik. `NOTICE.md` sudah dibuat sebagai awal.

## Inventaris fitur
| Fitur | Oblivion | Encore | Raco | Rencana / status |
|---|---|---|---|---|
| Profil performance/balance/powersave, lite | ada | ada | ada | satukan (Fase 3) |
| Auto deteksi game | polling dumpsys | binder | watcher | **SELESAI di kode**: polling cgroup di oblivd (belum dites device) |
| CPU governor/frekuensi | ada | ada (+PPM) | ada | satukan (Fase 3) |
| Pin thread berat ke big-core | ada | - | - | diganti helper C `oblivion_threadpinner`; runtime belum dites |
| Lock DDR/RAM | ada | ada | ada | satukan, tambah path (Fase 3) |
| GPU (GED, gpufreq v1/v2, Mali) | ada | ada | ada | satukan (Fase 3) |
| FPSGO, CCI, cpufreq power mode, dramboost | sebagian | ada | ada | gabung (Fase 3) |
| Setting per-game (lite, DND) | global saja | ada | sebagian | tambah per-game (config + WebUI) |
| Ikut Battery Saver | - | ada | ada | tambah (daemon: `settings get global low_power`, interval panjang) |
| Layar mati | ada | ada | ada | selesai di oblivd |
| Device mitigation | - | ada | ada | tambah |
| I/O + VM tweak | ada | ada | ada | satukan |
| Network (TCP) | - | ada | ada | tambah |
| ZRAM / swapfile | ZRAM | - | swapfile | gabung |
| Warna layar | ada | - | ada | sudah ada, cek saturasi |
| Renderer SkiaGL / SkiaVK | - | - | ada | Fase 5 (SkiaVK opt-in; ANGLE tidak) |
| Downscale per-game | - | - | ada | Fase 5 |
| Zetamin (prop SurfaceFlinger) | - | - | ada | tambah, opsional |
| Kill bg, fstrim, clear cache, DND | ada | DND | ada | satukan |
| Cooldown 2 menit, Gaming Pro | - | - | ada | tambah |
| Touch/pointer | ada | oplus tp | ada | satukan |
| Anti-bootloop | ada | - | - | DIBUANG (selesai) |
| Toast, log level, banner, multi bahasa | sebagian | ada | sebagian | tambah |
| Overlay in-game, FPS, crosshair, dll. | - | - | APK | DIBUANG |
| Fast charge (Kobo) | - | - | ada | DIBUANG |
| ANGLE | - | - | ada | DIBUANG |
| Thermal disable (Anya) | - | - | ada | Fase 4 |

## Bug/masalah di Oblivion v2.0 (status)
1. Anti-bootloop salah picu: **HILANG** (fitur dihapus).
2. WebUI import `kernelsu` dari https://esm.run: **MASIH ADA** (`webroot/index.html` baris ~11, `script.js` baris 1). Gagal offline, dan script dari internet bisa menjalankan perintah root. Fase 6: bundel lokal.
3. `pin_heavy_threads` pakai `awk $14+$15` (kolom geser kalau nama thread berspasi): **DIPERBAIKI** (buang `pid (comm) ` dulu; dites dengan nama berspasi).
4. Path DDR `/sys/kernel/helio-dvfsrc/dvfsrc_force_vcore_dvfs_opp` belum dicakup: **MASIH ADA** (Fase 3).
5. `kill_bg=1` force-stop semua app user yang jalan, termasuk keyboard/launcher pihak ketiga kalau tidak di whitelist: **MASIH ADA** (default `kill_bg=0`).
6. CRLF di module.prop/system.prop/webroot: **DIPERBAIKI** (semua LF + `.gitattributes` memaksa LF).
7. Versi log v2.5 vs module.prop v2.0: **DIPERBAIKI** (log membaca versi dari module.prop; sekarang `v2.1-alpha2`).
8. (Baru) `system.prop` Oblivion menyetel beberapa prop (`debug.sf.latch_unsignaled`, `debug.sf.disable_backpressure`, dll.) untuk semua perangkat; efeknya belum diaudit. Tinjau di Fase 5.
9. (Baru) Perubahan `config.prop` memaksa profil diterapkan ulang (perilaku lama dipertahankan).

## Konflik saat digabung
- PPM: Oblivion mematikan policy HARD_USER_LIMIT saat gaming, Encore memakainya untuk mengunci frekuensi. Pilih satu cara (Fase 3).
- Satu pengatur profil: sekarang `oblivd` -> `apply.sh`. Jangan tambah daemon/script lain yang menulis node yang sama.
- Backup nilai asli tiap node sebelum ditulis, restore dari backup: `backup_node/restore_node` baru dipakai di touch. Perluas di Fase 3.

## Strategi "semua chipset MediaTek"
Deteksi kemampuan, bukan daftar nama chipset: cek node ada atau tidak (PPM vs non-PPM, gpufreq vs gpufreqv2, GED, devfreq mali/dvfsrc, FPSGO, jumlah cluster dari cpufreq/policy*). Node tidak ada = dilewati dan dicatat di log. "Jalan di semua chipset" baru bisa diklaim setelah dites di beberapa device.

## Pertanyaan terbuka untuk pemilik (default dipakai kalau tidak dijawab)
1. SkiaVK opt-in dengan default SkiaGL? (default: ya)
2. Lisensi GPL v3 untuk seluruh modul kalau kode Raco memang tersalin? (default: perlu dibahas, lihat bagian Lisensi)
3. Info untuk test: tipe HP/chipset, versi Android, root manager (Magisk/KernelSU/APatch)?

## Langkah berikutnya
1. Pemilik: push isi `Project-oblivion-fase2-source.zip` ke repo (struktur apa adanya, termasuk folder `.github`), tunggu Actions selesai, unduh artifact zip. **Kirim log kalau build gagal.**
2. Pemilik: setelah build NDK berhasil, flash artifact di device; kirim `/data/adb/project_oblivion/daemon.log` + info HP (poin 3 di atas). Fase 1 dan Fase 2 belum dianggap selesai secara device sampai runtime diuji.
3. Pemilik: push source Fase 2 ke GitHub, jalankan Actions, kirim log jika build NDK gagal.
4. Pemilik: setelah artifact Android berhasil dibuat, install/flash di device dan kirim `daemon.log`, tipe HP/chipset, versi Android, dan root manager.
5. Claude: lanjut Fase 3 (integrasi profil CPU/GPU/DDR/IO/network/ZRAM) setelah Fase 2 lolos build NDK; jangan klaim ThreadPinner siap device sebelum uji runtime.


## Perbaikan WebUI setelah uji perangkat Helio G88 (11 Desember 2026)
- Ditemukan PID NULL karena WebUI mencari `service.sh`, bukan proses `oblivd`.
- WebUI kini memakai `pidof oblivd`, dengan fallback PID file yang divalidasi melalui `/proc/<pid>/comm`.
- Status banner kini membaca `mode` langsung dari `config.prop`, sehingga mode manual Performance/Balance/Powersave ditampilkan sesuai konfigurasi aktif.
- Dropdown kini membuka scrim sentuh yang menutup menu saat area luar diketuk; Escape, scroll, dan resize juga menutup dropdown.
- Overlay Settings dapat ditutup dengan mengetuk backdrop.
- Penyesuaian ukuran popup dan target sentuh untuk layar kecil.
- Belum diuji pada perangkat setelah patch; perlu build ulang, instalasi, dan verifikasi PID/status serta interaksi dropdown.


## WebUI alpha4 — status, dropdown, dan layout responsif (11 Desember 2026)
- Status banner memeriksa PID daemon `oblivd` melalui `pidof`, memvalidasi `/proc/<pid>/comm`, dan memakai PID file sebagai fallback.
- Saat mode Auto, status banner membaca `active_profile` agar status menunjukkan profil yang sedang diterapkan (gaming/performance/balance/powersave), bukan hanya label Auto.
- Mode manual tetap dibaca dari `config.prop`; pilihan Performance/Powersave/Auto tidak lagi bergantung pada PID query yang keliru.
- Dropdown memakai backdrop sentuh untuk menutup saat area luar diketuk; menu menghentikan propagasi pointer/click agar pilihan tetap bisa ditekan. Escape, scroll, dan resize juga menutup menu.
- CSS menggunakan viewport dinamis (`dvh`), `clamp()`, batas lebar, safe-area inset, breakpoint layar kecil/pendek, dan target sentuh minimal 48px agar UI menyesuaikan ukuran WebView.
- File WebUI root dan `module/webroot` disinkronkan karena paket Magisk mengambil isi folder `module/`.
- Versi source dinaikkan ke v2.1-alpha4 (versionCode 204).
- Belum diverifikasi di perangkat; perlu build/package ulang dan uji di Helio G88: PID, status manual, Auto profile, dropdown outside-tap, dan beberapa resolusi.
