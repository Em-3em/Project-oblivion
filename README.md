# Project Oblivion

Root module otomatis untuk **APatch**, **KernelSU**, dan **Magisk** yang mengatur profil performa secara dinamis antara **Game Mode** dan **Balance Mode**.

## Fitur Utama
- **Auto Game Detection:** Otomatis memindai game terpasang saat instalasi, saat booting, serta mendeteksi game baru begitu selesai di-install.
- **Dynamic Mode Switcher:** Beralih otomatis ke Game Mode saat game aktif di layar dan kembali ke Balance Mode saat keluar game atau layar mati.
- **MediaTek PPM Control:** Menonaktifkan pembatas performa (`FORCE_LIMIT`, `PWR_THRO`, `THERMAL`, `DLPT`, `HARD_USER_LIMIT`) saat bermain game tanpa mematikan kalibrasi voltase (`PTPOD`).
- **Engine-Based Thread Pinning:** Mendeteksi engine (`Unity`, `Unreal`, `Cocos`, `Godot`, `Native`) via `/proc/<pid>/maps` dan mengalihkan thread berat ke **Big Core**.
- **GPU & DDR Frequency Lock:** Mengunci frekuensi maksimal GPU (GED HAL / Mali Devfreq) dan RAM (DVFSRC OPP 0) selama sesi bermain.
- **Touch Latency Reduction:** Mengoptimalkan respons sentuhan (`usrtch`, `tpd_em_debounce_time`, dan `uclamp.latency_sensitive`).

## Instalasi & Konfigurasi
1. Unduh file `.zip` rilis terbaru dari halaman **[Releases](../../releases)**.
2. Flash melalui **APatch**, **KernelSU**, atau **Magisk**, lalu reboot.
3. Konfigurasi tersimpan di `/data/adb/project_oblivion/`:
   - `gamelist.txt` — Daftar game terdeteksi (bisa ditambah manual).
   - `blacklist.txt` — Daftar pengecualian aplikasi non-game.
   - `daemon.log` — Log aktivitas daemon.

## Monitoring Log (Termux)
```sh
su -c "tail -f /data/adb/project_oblivion/daemon.log"