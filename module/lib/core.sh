#!/system/bin/sh

CONF_DIR="${OBLIVION_CONF_DIR:-/data/adb/project_oblivion}"
CONF_FILE="$CONF_DIR/config.prop"
LOG_FILE="$CONF_DIR/daemon.log"
STATE_DIR="$CONF_DIR/backup"
mkdir -p "$CONF_DIR" "$STATE_DIR"

# Rotasi log ditangani oblivd (daemon.log -> daemon.log.old di atas 64KB)
log_msg() {
    echo "[$(date '+%H:%M:%S')] $1" >> "$LOG_FILE"
}

get_cfg() {
    val=$(grep "^$1=" "$CONF_FILE" 2>/dev/null | tail -n 1 | cut -d'=' -f2 | tr -d ' \r\n')
    [ -z "$val" ] && echo "$2" || echo "$val"
}

write_node() {
    [ -f "$2" ] || return 1
    chmod 644 "$2" 2>/dev/null
    echo "$1" > "$2" 2>/dev/null
}

backup_node() {
    [ -f "$1" ] && [ ! -f "$STATE_DIR/$2" ] && cat "$1" > "$STATE_DIR/$2" 2>/dev/null
}

restore_node() {
    if [ -f "$1" ] && [ -f "$STATE_DIR/$2" ]; then
        orig=$(cat "$STATE_DIR/$2" 2>/dev/null)
        [ -n "$orig" ] && write_node "$orig" "$1"
    fi
}

# Hitung Bitmask Big + Prime Core untuk Dual-Cluster (Helio) & Tri-Cluster (Dimensity)
detect_big_core_mask() {
    max_freq=0
    min_freq=999999999
    for f in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/cpuinfo_max_freq; do
        [ -f "$f" ] || continue
        freq=$(cat "$f" 2>/dev/null)
        [ -n "$freq" ] || continue
        [ "$freq" -gt "$max_freq" ] && max_freq="$freq"
        [ "$freq" -lt "$min_freq" ] && min_freq="$freq"
    done

    # Ambil semua core di atas cluster Little (midpoint antara min & max cluster)
    if [ "$max_freq" -gt "$min_freq" ]; then
        threshold=$(( (max_freq + min_freq) / 2 ))
    else
        threshold=$((max_freq * 80 / 100))
    fi

    mask=0
    for cpu_dir in /sys/devices/system/cpu/cpu[0-9]*; do
        freq_file="$cpu_dir/cpufreq/cpuinfo_max_freq"
        [ -f "$freq_file" ] || continue
        freq=$(cat "$freq_file" 2>/dev/null)
        if [ -n "$freq" ] && [ "$freq" -ge "$threshold" ]; then
            cpu_id=${cpu_dir##*cpu}
            mask=$((mask + (1 << cpu_id)))
        fi
    done

    [ "$mask" -eq 0 ] && mask=192
    printf "%x" "$mask"
}

# Deteksi Frekuensi Maksimal GPU (Mendukung Legacy gpufreq, gpufreqv2 Dimensity, GED & Devfreq)
detect_max_gpu_khz() {
    max_khz=0
    if [ -f "/proc/gpufreqv2/gpufreq_opp_dump" ]; then
        max_khz=$(grep -oE 'freq:[[:space:]]*[0-9]+' /proc/gpufreqv2/gpufreq_opp_dump 2>/dev/null | awk -F: '{print $2}' | tr -d ' ' | sort -rn | head -n 1)
    elif [ -f "/proc/gpufreq/gpufreq_opp_dump" ]; then
        max_khz=$(grep -oE 'freq = [0-9]+' /proc/gpufreq/gpufreq_opp_dump 2>/dev/null | awk '{print $3}' | sort -rn | head -n 1)
    fi

    if [ -z "$max_khz" ] || [ "$max_khz" -eq 0 ]; then
        for f in /sys/kernel/ged/hal/custom_upbound_gpu_freq /sys/class/devfreq/*mali*/max_freq /sys/class/devfreq/*.gpu/max_freq; do
            [ -f "$f" ] || continue
            val=$(cat "$f" 2>/dev/null)
            [ -n "$val" ] && [ "$val" -gt 10000000 ] && val=$((val / 1000))
            [ -n "$val" ] && [ "$val" -gt "$max_khz" ] && max_khz="$val"
        done
    fi
    echo "${max_khz:-0}"
}

# Hasil deteksi hardware di-cache supaya apply.sh yang dipanggil sering
# (mis. pin thread tiap beberapa detik) tidak menjalankan puluhan proses.
# Cache dibuat ulang tiap boot oleh `apply.sh init` (OBLIVION_REDETECT=1).
HW_CACHE="$CONF_DIR/hw.cache"
if [ "$OBLIVION_REDETECT" != "1" ] && [ -f "$HW_CACHE" ]; then
    . "$HW_CACHE"
else
    # Identifikasi SoC MediaTek (Helio / Dimensity)
    SOC_NAME=$(getprop ro.board.platform 2>/dev/null)
    [ -z "$SOC_NAME" ] && SOC_NAME=$(getprop ro.hardware 2>/dev/null)
    BIG_MASK=$(detect_big_core_mask)
    MAX_GPU_KHZ=$(detect_max_gpu_khz)
    printf 'SOC_NAME="%s"\nBIG_MASK="%s"\nMAX_GPU_KHZ="%s"\n' \
        "$SOC_NAME" "$BIG_MASK" "$MAX_GPU_KHZ" > "$HW_CACHE" 2>/dev/null
fi
