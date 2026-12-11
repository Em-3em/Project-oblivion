#!/system/bin/sh

# PPM MediaTek: Hanya matikan pembatas daya/user-limit, JANGAN matikan THERMAL
apply_mtk_ppm() {
    profile="$1"
    PPM_STATUS="/proc/ppm/policy_status"
    [ -f "$PPM_STATUS" ] || return

    if [ "$profile" = "gaming" ] || [ "$profile" = "performance" ]; then
        while IFS= read -r line; do
            case "$line" in
                *FORCE_LIMIT*|*PWR_THRO*|*DLPT*|*HARD_USER_LIMIT*)
                    idx=$(echo "$line" | sed -n 's/^\[\([0-9]*\)\].*/\1/p')
                    [ -n "$idx" ] && echo "$idx 0" > "$PPM_STATUS" 2>/dev/null
                    ;;
            esac
        done < "$PPM_STATUS"
    else
        while IFS= read -r line; do
            case "$line" in
                *FORCE_LIMIT*|*PWR_THRO*|*DLPT*|*HARD_USER_LIMIT*)
                    idx=$(echo "$line" | sed -n 's/^\[\([0-9]*\)\].*/\1/p')
                    [ -n "$idx" ] && echo "$idx 1" > "$PPM_STATUS" 2>/dev/null
                    ;;
            esac
        done < "$PPM_STATUS"
    fi
}

# CPU Governor & Frekuensi (Mendukung per-core & policy cluster Dimensity)
apply_cpu_tuning() {
    profile="$1"
    lite=$(get_cfg "lite_mode" "0")

    for cpu in /sys/devices/system/cpu/cpu[0-9]*/cpufreq /sys/devices/system/cpu/cpufreq/policy[0-9]*; do
        [ -d "$cpu" ] || continue
        max_hw=$(cat "$cpu/cpuinfo_max_freq" 2>/dev/null)
        min_hw=$(cat "$cpu/cpuinfo_min_freq" 2>/dev/null)
        [ -z "$max_hw" ] && continue

        case "$profile" in
            "gaming"|"performance")
                write_node "performance" "$cpu/scaling_governor"
                if [ "$lite" = "1" ] && [ "$profile" = "gaming" ]; then
                    write_node "$((max_hw * 82 / 100))" "$cpu/scaling_max_freq"
                else
                    write_node "$max_hw" "$cpu/scaling_max_freq"
                fi
                [ -n "$min_hw" ] && write_node "$min_hw" "$cpu/scaling_min_freq"
                ;;
            "powersave")
                write_node "powersave" "$cpu/scaling_governor" 2>/dev/null || write_node "schedutil" "$cpu/scaling_governor"
                write_node "$((max_hw * 60 / 100))" "$cpu/scaling_max_freq"
                [ -n "$min_hw" ] && write_node "$min_hw" "$cpu/scaling_min_freq"
                ;;
            *)
                write_node "schedutil" "$cpu/scaling_governor"
                write_node "$max_hw" "$cpu/scaling_max_freq"
                [ -n "$min_hw" ] && write_node "$min_hw" "$cpu/scaling_min_freq"
                ;;
        esac
    done
}

# GPU Tuning Universal (Helio gpufreq + Dimensity gpufreqv2 + GED + Mali/Immortalis Devfreq)
apply_gpu_tuning() {
    profile="$1"
    lite=$(get_cfg "lite_mode" "0")
    GED_HAL="/sys/kernel/ged/hal"
    GED_MOD="/sys/module/ged/parameters"

    target_khz="$MAX_GPU_KHZ"
    if [ "$lite" = "1" ] && [ "$profile" = "gaming" ] && [ "$MAX_GPU_KHZ" -gt 0 ]; then
        target_khz=$((MAX_GPU_KHZ * 82 / 100))
    fi

    if [ "$profile" = "gaming" ] || [ "$profile" = "performance" ]; then
        write_node "100" "$GED_HAL/gpu_boost_level"
        write_node "1" "$GED_MOD/gx_game_mode"
        write_node "1" "$GED_MOD/gx_force_cpu_boost"
        write_node "1" "$GED_MOD/boost_gpu_enable"

        if [ "$target_khz" -gt 0 ]; then
            write_node "$target_khz" "$GED_HAL/custom_upbound_gpu_freq"
            write_node "$target_khz" "$GED_HAL/custom_boost_gpu_freq"
            write_node "$target_khz" "/proc/gpufreq/gpufreq_opp_freq"
        fi

        # Dimensity gpufreqv2 OPP 0 lock (jika tidak Lite Mode)
        if [ -f "/proc/gpufreqv2/fix_target_opp_index" ]; then
            [ "$lite" = "1" ] && write_node "2" "/proc/gpufreqv2/fix_target_opp_index" || write_node "0" "/proc/gpufreqv2/fix_target_opp_index"
        fi
    else
        write_node "-1" "$GED_HAL/gpu_boost_level"
        write_node "0" "$GED_MOD/gx_game_mode"
        write_node "0" "$GED_MOD/gx_force_cpu_boost"
        write_node "0" "$GED_MOD/boost_gpu_enable"
        write_node "0" "$GED_HAL/custom_boost_gpu_freq"
        write_node "0" "/proc/gpufreq/gpufreq_opp_freq"
        write_node "-1" "/proc/gpufreqv2/fix_target_opp_index"
        [ "$MAX_GPU_KHZ" -gt 0 ] && write_node "$MAX_GPU_KHZ" "$GED_HAL/custom_upbound_gpu_freq"
    fi

    # Mali & Immortalis Devfreq
    for devfreq in /sys/class/devfreq/*mali* /sys/class/devfreq/*.gpu /sys/class/misc/mali0/device/devfreq/*; do
        [ -d "$devfreq" ] || continue
        if [ -f "$devfreq/available_frequencies" ]; then
            hi_freq=$(tr ' ' '\n' < "$devfreq/available_frequencies" | grep -E '^[0-9]+$' | sort -rn | head -n 1)
            lo_freq=$(tr ' ' '\n' < "$devfreq/available_frequencies" | grep -E '^[0-9]+$' | sort -n | head -n 1)
        else
            hi_freq=$(cat "$devfreq/max_freq" 2>/dev/null)
            lo_freq=$(cat "$devfreq/min_freq" 2>/dev/null)
        fi

        if [ "$profile" = "gaming" ] || [ "$profile" = "performance" ]; then
            if [ -n "$hi_freq" ]; then
                use_freq="$hi_freq"
                [ "$lite" = "1" ] && [ "$profile" = "gaming" ] && use_freq=$((hi_freq * 82 / 100))
                write_node "$use_freq" "$devfreq/max_freq"
                write_node "$use_freq" "$devfreq/min_freq"
            fi
        elif [ -n "$lo_freq" ] && [ -n "$hi_freq" ]; then
            write_node "$lo_freq" "$devfreq/min_freq"
            write_node "$hi_freq" "$devfreq/max_freq"
        fi
    done

    # Mali Power Policy & FPSGO
    MALI_PWR="/sys/class/misc/mali0/device/power_policy"
    if [ "$profile" = "gaming" ] || [ "$profile" = "performance" ]; then
        write_node "always_on" "$MALI_PWR"
        write_node "1" "/sys/kernel/fpsgo/common/fpsgo_enable"
        write_node "1" "/sys/kernel/fpsgo/fbt/boost_ta"
    else
        write_node "coarse_demand" "$MALI_PWR"
        write_node "0" "/sys/kernel/fpsgo/fbt/boost_ta"
    fi
}