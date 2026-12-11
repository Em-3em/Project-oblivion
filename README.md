# Project Oblivion

Modul Magisk/KernelSU/APatch untuk performa & game di semua chipset MediaTek
(Helio / Dimensity). Arsitektur: **daemon C kecil (`oblivd`) + script shell**.

- `daemon/oblivd.c` mendeteksi game di depan, status layar, dan perubahan config,
  lalu memanggil `module/apply.sh`. Daemon tidak menulis node kernel sendiri.
- `module/apply.sh` + `module/lib/*.sh` menerapkan profil (CPU, GPU, DDR, I/O, touch, ZRAM, warna).
- `module/webroot` adalah WebUI (dibuka dari manager).

Status: **alpha, belum dites di device**. Lihat `point.md` untuk rencana dan progres.

## Build
Push ke GitHub; Actions akan menjalankan tes, meng-compile ARM64/ARM32 dengan NDK,
dan menghasilkan `Project-Oblivion-*.zip` di tab Actions (artifact). Push tag `v*`
untuk membuat Release otomatis.

Lokal (hanya tes daemon di host): `make test`

## Lisensi
Belum ditentukan, lihat bagian "Lisensi" di `point.md` sebelum dibagikan.


## ThreadPinner (Fase 2)

`oblivion_threadpinner` membaca policy CPUFreq, core online, CPU part ARM, dan `Cpus_allowed_list`. Ia hanya memilih thread engine yang namanya cocok dan menunjukkan aktivitas CPU selama sampel 1,2 detik. Jalankan `--plan` untuk melihat mask tanpa mengubah affinity. Perangkat dengan topologi homogen tidak dipaksa pinning.
