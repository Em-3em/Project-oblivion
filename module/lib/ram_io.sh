#!/system/bin/sh

# 1. Opsi Manual Kunci Frekuensi RAM / DDR (Aktif HANYA jika ram_lock=1)
apply_manual_ram_lock() {
    profile="$1"
    ram_lock=$(get_cfg "ram_lock" "0")

    # Jika ram_lock=0 (default) atau bukan mode gaming/performance, bebaskan ke auto (-1)
    if [ "$ram_lock" != "1" ] || { [ "$profile" != "gaming" ] && [ "$profile" != "performance" ]; }; then
        for dvfs in /sys/devices/platform/*.dvfsrc/helio-dvfsrc/dvfsrc_force_vcore_dvfs_opp /sys/kernel/helio-dvfsrc/dvfsrc_force_vcore_dvfs_opp /proc/perfmgr/boost_ctrl/dram_ctrl/ddr; do
            write_node "-1" "$dvfs"
        done
        for ddr_df in /sys/class/devfreq/*dvfsrc* /sys/class/devfreq/*dram*; do
            [ -f "$ddr_df/available_frequencies" ] || continue
            lo=$(tr ' ' '\n' < "$ddr_df/available_frequencies" | grep -E '^[0-9]+$' | sort -n | head -n 1)
            [ -n "$lo" ] && write_node "$lo" "$ddr_df/min_freq"
        done
        return
    fi

    # Jika ram_lock=1 diaktifkan manual oleh user saat Gaming/Performance
    for dvfs in /sys/devices/platform/*.dvfsrc/helio-dvfsrc/dvfsrc_force_vcore_dvfs_opp /sys/kernel/helio-dvfsrc/dvfsrc_force_vcore_dvfs_opp /proc/perfmgr/boost_ctrl/dram_ctrl/ddr; do
        write_node "0" "$dvfs"
    done
    for ddr_df in /sys/class/devfreq/*dvfsrc* /sys/class/devfreq/*dram*; do
        [ -f "$ddr_df/available_frequencies" ] || continue
        hi=$(tr ' ' '\n' < "$ddr_df/available_frequencies" | grep -E '^[0-9]+$' | sort -rn | head -n 1)
        [ -n "$hi" ] && write_node "$hi" "$ddr_df/min_freq"
    done
}

# 2. Konfigurator ZRAM (Adaptasi Project Raco rswap)
apply_zram_config() {
    algo=$(get_cfg "zram_algo" "default")
    size_mb=$(get_cfg "zram_size_mb" "0")
    ZRAM_DEV="/dev/block/zram0"
    ZRAM_SYS="/sys/block/zram0"

    [ -d "$ZRAM_SYS" ] || return

    # Ubah ukuran & algoritma ZRAM jika disetel manual (> 0 atau bukan default)
    if [ "$size_mb" -gt 0 ] || [ "$algo" != "default" ]; then
        cur_bytes=$(cat "$ZRAM_SYS/disksize" 2>/dev/null || echo 0)
        target_bytes=$((size_mb * 1024 * 1024))

        if [ "$size_mb" -gt 0 ] && [ "$cur_bytes" -ne "$target_bytes" ]; then
            swapoff "$ZRAM_DEV" >/dev/null 2>&1
            echo 1 > "$ZRAM_SYS/reset" 2>/dev/null
            [ "$algo" != "default" ] && write_node "$algo" "$ZRAM_SYS/comp_algorithm"
            echo "$target_bytes" > "$ZRAM_SYS/disksize" 2>/dev/null
            mkswap "$ZRAM_DEV" >/dev/null 2>&1
            swapon "$ZRAM_DEV" >/dev/null 2>&1
            log_msg "[ZRAM] Diatur ke ${size_mb}MB (algo: $algo)"
        elif [ "$algo" != "default" ]; then
            write_node "$algo" "$ZRAM_SYS/comp_algorithm"
        fi
    fi
}

# 3. Virtual Memory & I/O Scheduler (Adaptasi Project Raco zetamin & kobo)
apply_vm_io_tuning() {
    profile="$1"
    user_sched=$(get_cfg "io_sched" "default")

    if [ "$profile" = "gaming" ] || [ "$profile" = "performance" ]; then
        write_node "60" "/proc/sys/vm/swappiness"
        write_node "60" "/proc/sys/vm/vfs_cache_pressure"
        write_node "30" "/proc/sys/vm/dirty_ratio"
        write_node "15" "/proc/sys/vm/dirty_background_ratio"
        write_node "0" "/proc/sys/vm/page-cluster"
        read_ahead="256"
    elif [ "$profile" = "powersave" ]; then
        write_node "130" "/proc/sys/vm/swappiness"
        write_node "120" "/proc/sys/vm/vfs_cache_pressure"
        read_ahead="64"
    else
        write_node "100" "/proc/sys/vm/swappiness"
        write_node "100" "/proc/sys/vm/vfs_cache_pressure"
        write_node "20" "/proc/sys/vm/dirty_ratio"
        write_node "10" "/proc/sys/vm/dirty_background_ratio"
        read_ahead="128"
    fi

    for q in /sys/block/mmcblk*/queue /sys/block/sd*/queue; do
        [ -d "$q" ] || continue
        write_node "0" "$q/iostats"
        write_node "0" "$q/add_random"
        write_node "2" "$q/rq_affinity"
        write_node "$read_ahead" "$q/read_ahead_kb"
        if [ "$user_sched" != "default" ] && [ -f "$q/scheduler" ]; then
            grep -q "$user_sched" "$q/scheduler" 2>/dev/null && write_node "$user_sched" "$q/scheduler"
        fi
    done
}