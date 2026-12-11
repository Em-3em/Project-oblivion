<<<<<<< HEAD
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
=======
<div align="center">

# 👑 Project Oblivion
**Castle Oblivion · Modular Performance & Kernel Engine for MediaTek SoCs**

![Version](https://img.shields.io/badge/Version-v2.0-5CE1E6?style=for-the-badge)
![Platform](https://img.shields.io/badge/SoC-MediaTek-F5C869?style=for-the-badge)
![Root](https://img.shields.io/badge/Root-APatch%20%7C%20KernelSU%20%7C%20Magisk-1E2538?style=for-the-badge)
![WebUI](https://img.shields.io/badge/WebUI-Castle%20Oblivion-5CE1E6?style=for-the-badge)

*A lightweight, modular root engine designed to eliminate frame drops, lock memory bandwidth, optimize ZRAM/I/O, and deliver full visual control through a dedicated KernelSU/APatch WebUI.*

</div>

---

## ✨ Key Features

### ⚡ Chamber Engine (CPU, GPU & SoC Tuning)
* **Adaptive Operation Modes:**
  * **Auto (`mode=auto`):** Dynamically triggers performance tuning and Big-Core pinning only when an app listed in `gamelist.txt` is running in the foreground.
  * **Performance (`mode=performance`):** Locks maximum CPU/GPU performance profiles continuously.
  * **Powersave (`mode=powersave`):** Caps frequencies and scales down background overhead to maximize battery life.
* **Big-Core Engine Pinning:** Isolates and pins heavy rendering and game threads onto performance cores (`lib/game_engine.sh` & `lib/cpu_gpu.sh`).
* **Manual DDR / RAM Lock (`ram_lock`):** Locks DRAM/DDR memory controller frequencies to prevent bandwidth throttling during intense 3D rendering.
* **Lite Mode (`lite_mode`):** Balanced governor tuning with conservative thermal headroom for daily usage.
* **Smart Game Automation:**
  * **Auto Game Detection (`auto_scan`):** Automatically scans newly installed games and appends them to `gamelist.txt` while respecting `blacklist.txt`.
  * **Auto Do Not Disturb (`auto_dnd`):** Silences notifications automatically while gaming.
  * **Background App Cleaner (`kill_bg`):** Reclaims free RAM upon game launch while keeping essential apps in `whitelist.txt` alive.

### 💾 ZRAM & I/O Manager (`lib/ram_io.sh`)
* **Dynamic I/O Scheduler (`io_sched`):** Reads available kernel block schedulers (`mq-deadline`, `kyber`, `bfq`, `none`, etc.) and applies low-latency queue scheduling.
* **Custom ZRAM Compression (`zram_algo`):** Supports runtime switching between kernel-supported compression algorithms (`lz4`, `zstd`, `lzo-rle`, `lzo`).
* **Configurable ZRAM Capacity (`zram_size_mb`):** Resize swap capacity on the fly (`2048 MB` up to `8192 MB`, or `0` for kernel default).

### 🎨 Display & Touch Calibration (`lib/display_touch.sh`)
* **Per-Channel RGB Gain:** Fine-tune display color temperature (`color_r`, `color_g`, `color_b`).
* **Color Saturation (`color_sat`):** Adjust panel vibrancy from `50%` to `180%`.
* **Touch & Pointer Responsiveness (`pointer_speed`):** Calibrate input pointer speed (`-7` to `+7`) with one-tap default reset.

### 🃏 Castle Oblivion WebUI
* Native integration with **APatch** and **KernelSU** WebUI (`webroot/`).
* Real-time daemon status & `service.sh` PID monitor.
* **Memory Deck Manager:** Search installed packages, link games to `gamelist.txt`, exclude non-games via `blacklist.txt`, and protect background apps via `whitelist.txt`.
* **Personalization:** Custom banner uploader (supports PNG, JPG, GIF, WEBP, BMP), Material You **Monet** dynamic colors, **Gaussian / Progressive** blur modes, and bilingual support (**English** & **Bahasa Indonesia**).

---

## 📁 Module Architecture

```text
Project-Oblivion/
├── META-INF/com/google/android/
│   ├── update-binary
│   └── updater-script
├── lib/
│   ├── core.sh              # Core helpers, logging & config parser
│   ├── cpu_gpu.sh           # MediaTek CPU/GPU & DDR frequency control
│   ├── display_touch.sh     # RGB, saturation & pointer speed calibration
│   ├── game_engine.sh       # Foreground app watcher, Big-Core pinning & DND
│   └── ram_io.sh            # ZRAM resizing, compression & I/O scheduler
├── system/bin/
│   └── oblivion_util        # Command-line utility
├── webroot/
│   ├── index.html           # Castle Oblivion WebUI layout
│   └── assets/
│       ├── style.css        # Theme styling, Monet & progressive blur
│       ├── script.js        # KernelSU/APatch API bridge & Memory Deck logic
│       └── lang/
│           ├── en.json      # English localization
│           └── id.json      # Indonesian localization
├── action.sh                # Manager action button handler
├── customize.sh             # Installer script & initial game scanner
├── module.prop              # Module metadata
├── post-fs-data.sh          # Early boot stage initialization
├── service.sh               # Main background daemon
├── system.prop              # System properties overrides
└── uninstall.sh             # Clean removal script
```

---

## ⚙️ Configuration Reference

All runtime configurations are stored in `/data/adb/project_oblivion/`:

| File | Purpose |
| :--- | :--- |
| `config.prop` | Stores mode, DDR lock, ZRAM, I/O scheduler, RGB, and touch parameters |
| `gamelist.txt` | Package names that trigger performance & Big-Core pinning |
| `blacklist.txt` | Non-game packages ignored by the automatic game scanner |
| `whitelist.txt` | Protected background packages preserved when `kill_bg=1` |

<details>
<summary><b>View Default <code>config.prop</code></b></summary>

```properties
mode=auto
ram_lock=0
lite_mode=0
auto_dnd=0
kill_bg=0
auto_scan=1
io_sched=default
zram_algo=default
zram_size_mb=0
color_r=100
color_g=100
color_b=100
color_sat=100
pointer_speed=0
```
</details>

---

## 🚀 Installation

1. Download the latest `Project-Oblivion_v2.0.zip` from the [Releases](../../releases) page.
2. Open **APatch**, **KernelSU**, or **Magisk**.
3. Go to **Modules** → **Install from storage** and select the downloaded ZIP file.
4. Wait for hardware detection and initial game scanning to complete, then **Reboot**.
5. Open the **WebUI** button on the **Project Oblivion** module card (or use KSU WebUI Standalone) to configure your profile.

---

## 👤 Author

* **Em** — Creator & Maintainer of **Project Oblivion**
>>>>>>> 294ddf2455382ef1918787c5ee1b00f07ff108a0
