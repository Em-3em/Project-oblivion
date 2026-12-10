#!/system/bin/sh

CONF_DIR="/data/adb/project_oblivion"
LOG_FILE="$CONF_DIR/daemon.log"
STATE_DIR="$CONF_DIR/backup"
mkdir -p "$CONF_DIR" "$STATE_DIR"

log_msg() {
    echo "[$(date '+%H:%M:%S')] $1" >> "$LOG_FILE"
}

write_node() {
    [ -f "$2" ] || return 1
    chmod 644 "$2" 2>/dev/null
    echo "$1" > "$2" 2>/dev/null
}

backup_node() {
    node="$1"
    name="$2"
    if [ -f "$node" ] && [ ! -f "$STATE_DIR/$name" ]; then
        cat "$node" > "$STATE_DIR/$name" 2>/dev/null
    fi
}

restore_node() {
    node="$1"
    name="$2"
    if [ -f "$node" ] && [ -f "$STATE_DIR/$name" ]; then
        orig=$(cat "$STATE_DIR/$name" 2>/dev/null)
        [ -n "$orig" ] && write_node "$orig" "$node"
    fi
}

# 1. Hitung Hex Bitmask untuk Big Core secara otomatis
get_big_core_mask() {
    max_freq=0
    for f in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/cpuinfo_max_freq; do
        [ -f "$f" ] || continue
        freq=$(cat "$f" 2>/dev/null)
        [ -n "$freq" ] && [ "$freq" -gt "$max_freq" ] && max_freq="$freq"
    done

    threshold=$((max_freq * 90 / 100))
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

# Deteksi frekuensi tertinggi GPU
get_max_gpu_khz() {
    max_khz=0
    if [ -f "/proc/gpufreq/gpufreq_opp_dump" ]; then
        max_khz=$(grep -oE 'freq = [0-9]+' /proc/gpufreq/gpufreq_opp_dump 2>/dev/null | awk '{print $3}' | sort -rn | head -n 1)
    fi
    if [ -z "$max_khz" ] || [ "$max_khz" -eq 0 ]; then
        for f in /sys/kernel/ged/hal/custom_upbound_gpu_freq /sys/class/devfreq/*mali*/max_freq; do
            if [ -f "$f" ]; then
                val=$(cat "$f" 2>/dev/null)
                [ -n "$val" ] && [ "$val" -gt 10000000 ] && val=$((val / 1000))
                [ -n "$val" ] && [ "$val" -gt "$max_khz" ] && max_khz="$val"
            fi
        done
    fi
    echo "$max_khz"
}

BIG_MASK=$(get_big_core_mask)
MAX_GPU_KHZ=$(get_max_gpu_khz)

# 2. Kontrol MediaTek PPM
set_mtk_ppm() {
    mode="$1"
    PPM_STATUS="/proc/ppm/policy_status"

    if [ -f "$PPM_STATUS" ]; then
        if [ "$mode" = "game" ]; then
            while IFS= read -r line; do
                case "$line" in
                    *FORCE_LIMIT*|*PWR_THRO*|*THERMAL*|*DLPT*|*HARD_USER_LIMIT*)
                        idx=$(echo "$line" | sed -n 's/^\[\([0-9]*\)\].*/\1/p')
                        [ -n "$idx" ] && echo "$idx 0" > "$PPM_STATUS" 2>/dev/null
                        ;;
                esac
            done < "$PPM_STATUS"
        else
            while IFS= read -r line; do
                case "$line" in
                    *FORCE_LIMIT*|*PWR_THRO*|*THERMAL*|*DLPT*|*HARD_USER_LIMIT*)
                        idx=$(echo "$line" | sed -n 's/^\[\([0-9]*\)\].*/\1/p')
                        [ -n "$idx" ] && echo "$idx 1" > "$PPM_STATUS" 2>/dev/null
                        ;;
                esac
            done < "$PPM_STATUS"
        fi
    elif [ -f "/proc/ppm/enabled" ]; then
        [ "$mode" = "game" ] && write_node "0" "/proc/ppm/enabled" || write_node "1" "/proc/ppm/enabled"
    fi
}

# 3. Kunci Frekuensi RAM (DDR / DVFSRC)
set_ram_lock() {
    mode="$1"
    DVFSRC_OPP="/sys/devices/platform/10012000.dvfsrc/helio-dvfsrc/dvfsrc_force_vcore_dvfs_opp"
    PERFMGR_DDR="/proc/perfmgr/boost_ctrl/dram_ctrl/ddr"

    if [ "$mode" = "game" ]; then
        write_node "0" "$DVFSRC_OPP"
        write_node "0" "$PERFMGR_DDR"
    else
        write_node "-1" "$DVFSRC_OPP"
        write_node "-1" "$PERFMGR_DDR"
    fi
}

# 4. Kunci Frekuensi Maksimal GPU (GED / GPUFREQ / Mali Devfreq)
set_gpu_lock() {
    mode="$1"
    GED_HAL="/sys/kernel/ged/hal"
    GED_MOD="/sys/module/ged/parameters"

    if [ "$mode" = "game" ]; then
        write_node "100" "$GED_HAL/gpu_boost_level"
        write_node "1" "$GED_MOD/gx_game_mode"
        write_node "1" "$GED_MOD/gx_force_cpu_boost"
        write_node "1" "$GED_MOD/boost_gpu_enable"

        if [ -n "$MAX_GPU_KHZ" ] && [ "$MAX_GPU_KHZ" -gt 0 ]; then
            write_node "$MAX_GPU_KHZ" "$GED_HAL/custom_upbound_gpu_freq"
            write_node "$MAX_GPU_KHZ" "$GED_HAL/custom_boost_gpu_freq"
            write_node "$MAX_GPU_KHZ" "/proc/gpufreq/gpufreq_opp_freq"
        fi
    else
        write_node "-1" "$GED_HAL/gpu_boost_level"
        write_node "0" "$GED_MOD/gx_game_mode"
        write_node "0" "$GED_MOD/gx_force_cpu_boost"
        write_node "0" "$GED_MOD/boost_gpu_enable"
        write_node "0" "$GED_HAL/custom_boost_gpu_freq"
        write_node "0" "/proc/gpufreq/gpufreq_opp_freq"
        [ -n "$MAX_GPU_KHZ" ] && [ "$MAX_GPU_KHZ" -gt 0 ] && write_node "$MAX_GPU_KHZ" "$GED_HAL/custom_upbound_gpu_freq"
    fi

    for devfreq in /sys/class/devfreq/*mali* /sys/class/misc/mali0/device/devfreq/*; do
        [ -d "$devfreq" ] || continue
        if [ -f "$devfreq/available_frequencies" ]; then
            hi_freq=$(tr ' ' '\n' < "$devfreq/available_frequencies" | grep -E '^[0-9]+$' | sort -rn | head -n 1)
            lo_freq=$(tr ' ' '\n' < "$devfreq/available_frequencies" | grep -E '^[0-9]+$' | sort -n | head -n 1)
        else
            hi_freq=$(cat "$devfreq/max_freq" 2>/dev/null)
            lo_freq=$(cat "$devfreq/min_freq" 2>/dev/null)
        fi

        if [ "$mode" = "game" ] && [ -n "$hi_freq" ]; then
            write_node "$hi_freq" "$devfreq/max_freq"
            write_node "$hi_freq" "$devfreq/min_freq"
        elif [ "$mode" = "balance" ] && [ -n "$lo_freq" ] && [ -n "$hi_freq" ]; then
            write_node "$lo_freq" "$devfreq/min_freq"
            write_node "$hi_freq" "$devfreq/max_freq"
        fi
    done

    MALI_PWR="/sys/class/misc/mali0/device/power_policy"
    if [ -f "$MALI_PWR" ]; then
        if [ "$mode" = "game" ]; then
            write_node "always_on" "$MALI_PWR"
        else
            write_node "coarse_demand" "$MALI_PWR"
        fi
    fi
}

# 5. Pengurangan Touch Latency & Input Scheduler Boost
set_touch_boost() {
    mode="$1"
    TPD_DEB="/sys/module/tpd/parameters/tpd_em_debounce_time"
    TPD_DEB0="/sys/module/tpd/parameters/tpd_em_debounce_time0"
    backup_node "$TPD_DEB" "tpd_deb"
    backup_node "$TPD_DEB0" "tpd_deb0"

    if [ "$mode" = "game" ]; then
        write_node "1" "/proc/perfmgr/tchbst/user/usrtch"
        write_node "0" "$TPD_DEB"
        write_node "0" "$TPD_DEB0"
        write_node "1" "/proc/touchpanel/game_switch_enable"
        write_node "0" "/proc/touchpanel/oplus_tp_limit_enable"
        write_node "1" "/proc/touchpanel/oplus_tp_direction"
        write_node "1" "/sys/devices/virtual/touch/touch_dev/bump_sample_rate"
        write_node "1" "/dev/cpuctl/top-app/cpu.uclamp.latency_sensitive"
        write_node "20" "/dev/cpuctl/top-app/cpu.uclamp.min"
        write_node "1" "/dev/stune/top-app/schedtune.prefer_idle"
        write_node "15" "/dev/stune/top-app/schedtune.boost"
    else
        write_node "0" "/proc/perfmgr/tchbst/user/usrtch"
        restore_node "$TPD_DEB" "tpd_deb"
        restore_node "$TPD_DEB0" "tpd_deb0"
        write_node "0" "/proc/touchpanel/game_switch_enable"
        write_node "1" "/proc/touchpanel/oplus_tp_limit_enable"
        write_node "0" "/proc/touchpanel/oplus_tp_direction"
        write_node "0" "/sys/devices/virtual/touch/touch_dev/bump_sample_rate"
        write_node "0" "/dev/cpuctl/top-app/cpu.uclamp.latency_sensitive"
        write_node "0" "/dev/cpuctl/top-app/cpu.uclamp.min"
        write_node "0" "/dev/stune/top-app/schedtune.prefer_idle"
        write_node "0" "/dev/stune/top-app/schedtune.boost"
    fi
}

# 6. Deteksi Game Engine dari Memory Maps
detect_game_engine() {
    pid="$1"
    [ -r "/proc/$pid/maps" ] || { echo "Unknown"; return; }

    libs=$(grep -oE '[^/]+\.so' "/proc/$pid/maps" 2>/dev/null | sort -u)

    case "$libs" in
        *libunity.so*|*libil2cpp.so*) echo "Unity" ;;
        *libUE4.so*|*libUnreal.so*)   echo "Unreal" ;;
        *libcocos*.so*)               echo "Cocos" ;;
        *libgodot*.so*)               echo "Godot" ;;
        *)                            echo "Native" ;;
    esac
}

# 7. Pinning Thread Berat ke Big Core
pin_heavy_threads() {
    pkg="$1"
    engine="$2"

    pid=$(pidof "$pkg" 2>/dev/null | awk '{print $1}')
    [ -z "$pid" ] && return
    [ ! -d "/proc/$pid/task" ] && return

    pinned_count=0

    for task_dir in /proc/"$pid"/task/*; do
        [ -f "$task_dir/comm" ] || continue
        tid=${task_dir##*/}
        comm=$(cat "$task_dir/comm" 2>/dev/null)

        case "$engine" in
            "Unity")
                case "$comm" in
                    UnityMain*|UnityGfxDeviceW*|UnityMultiRende*|Worker\ Thread*)
                        taskset -p "$BIG_MASK" "$tid" >/dev/null 2>&1
                        pinned_count=$((pinned_count + 1))
                        ;;
                esac
                ;;
            "Unreal")
                case "$comm" in
                    GameThread*|RenderThread*|RHIThread*|TaskGraphThread*)
                        taskset -p "$BIG_MASK" "$tid" >/dev/null 2>&1
                        pinned_count=$((pinned_count + 1))
                        ;;
                esac
                ;;
            "Cocos"|"Godot")
                case "$comm" in
                    GLThread*|GodotEngine*)
                        taskset -p "$BIG_MASK" "$tid" >/dev/null 2>&1
                        pinned_count=$((pinned_count + 1))
                        ;;
                esac
                ;;
        esac
    done

    if [ "$pinned_count" -eq 0 ]; then
        top_tids=$(
            for stat_file in /proc/"$pid"/task/*/stat; do
                [ -f "$stat_file" ] || continue
                awk '{
                    tid=$1;
                    cpu_time=$14+$15;
                    print cpu_time, tid
                }' "$stat_file" 2>/dev/null
            done | sort -rn | head -n 3 | awk '{print $2}'
        )
        for tid in $top_tids; do
            [ -n "$tid" ] && taskset -p "$BIG_MASK" "$tid" >/dev/null 2>&1
        done
    fi
}

# 8. Pemindai Otomatis Game Terpasang & Game Baru
scan_installed_games() {
    GAMELIST="$CONF_DIR/gamelist.txt"
    BLACKLIST="$CONF_DIR/blacklist.txt"
    touch "$GAMELIST" "$BLACKLIST"

    added=0
    for line in $(pm list packages -3 2>/dev/null); do
        pkg=${line#package:}
        pkg=$(echo "$pkg" | tr -d ' \r\n')
        [ -z "$pkg" ] && continue

        grep -Fxq "$pkg" "$GAMELIST" 2>/dev/null && continue
        grep -Fxq "$pkg" "$BLACKLIST" 2>/dev/null && continue

        is_game=0
        pkg_dump=$(dumpsys package "$pkg" 2>/dev/null)

        case "$pkg_dump" in
            *"category=0"*|*"IS_GAME"*) is_game=1 ;;
        esac

        if [ "$is_game" -eq 0 ]; then
            lib_dir=$(echo "$pkg_dump" | grep -m 1 "nativeLibraryDir=" | cut -d'=' -f2 | tr -d ' \r\n')
            if [ -n "$lib_dir" ] && [ -d "$lib_dir" ]; then
                libs=$(ls "$lib_dir"/*/*.so 2>/dev/null)
                case "$libs" in
                    *libunity.so*|*libil2cpp.so*|*libUE4.so*|*libUnreal.so*|*libcocos*|*libgodot*|*libgdx.so*|*libfmod.so*|*libcri_ware*)
                        is_game=1
                        ;;
                esac
            fi
        fi

        if [ "$is_game" -eq 0 ]; then
            code_path=$(echo "$pkg_dump" | grep -m 1 "codePath=" | cut -d'=' -f2 | tr -d ' \r\n')
            if [ -f "$code_path/base.apk" ]; then
                if toybox unzip -l "$code_path/base.apk" 2>/dev/null | grep -qE "libunity\.so|libil2cpp\.so|libUE4\.so|libUnreal\.so|libcocos|libgodot|libgdx\.so"; then
                    is_game=1
                fi
            fi
        fi

        if [ "$is_game" -eq 1 ]; then
            echo "$pkg" >> "$GAMELIST"
            log_msg "[AUTO-SCAN] Game terdeteksi & ditambahkan: $pkg"
            added=$((added + 1))
        fi
    done

    [ "$added" -gt 0 ] && log_msg "[AUTO-SCAN] Total $added game baru berhasil ditambahkan."
}

# Profil Mode Utama
enter_game_mode() {
    pkg="$1"
    pid=$(pidof "$pkg" 2>/dev/null | awk '{print $1}')
    engine=$(detect_game_engine "$pid")

    log_msg ">>> GAME MODE | Game: $pkg | Engine: $engine | BigMask: 0x$BIG_MASK | MaxGPU: ${MAX_GPU_KHZ}kHz"

    set_mtk_ppm "game"
    set_ram_lock "game"
    set_gpu_lock "game"
    set_touch_boost "game"
    write_node "60" "/proc/sys/vm/swappiness"

    for cpu in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_governor; do
        write_node "performance" "$cpu"
    done

    pin_heavy_threads "$pkg" "$engine"
    echo "$engine"
}

enter_balance_mode() {
    log_msg "<<< BALANCE MODE | PPM, DDR, GPU & Touch dipulihkan ke normal"

    set_mtk_ppm "balance"
    set_ram_lock "balance"
    set_gpu_lock "balance"
    set_touch_boost "balance"
    write_node "100" "/proc/sys/vm/swappiness"

    for cpu in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_governor; do
        write_node "schedutil" "$cpu"
    done
}