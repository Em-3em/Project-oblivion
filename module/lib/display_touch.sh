#!/system/bin/sh

# 1. Color Adjustment Universal (KCAL Kernel + SurfaceFlinger 4x4 Color Matrix)
apply_color_adjustment() {
    r=$(get_cfg "color_r" "100")
    g=$(get_cfg "color_g" "100")
    b=$(get_cfg "color_b" "100")
    sat=$(get_cfg "color_sat" "100")

    # A. Jalur Kernel KCAL (jika kernel mendukung)
    KCAL_DIR="/sys/devices/platform/kcal_ctrl.0"
    if [ -d "$KCAL_DIR" ]; then
        write_node "1" "$KCAL_DIR/kcal_enable"
        write_node "$((r * 256 / 100)) $((g * 256 / 100)) $((b * 256 / 100))" "$KCAL_DIR/kcal"
        write_node "$((255 + (sat - 100) * 128 / 100))" "$KCAL_DIR/kcal_sat"
        return
    fi

    # B. Jalur Universal SurfaceFlinger (Berjalan di semua kernel MediaTek tanpa KCAL)
    if [ "$r" -eq 100 ] && [ "$g" -eq 100 ] && [ "$b" -eq 100 ] && [ "$sat" -eq 100 ]; then
        service call SurfaceFlinger 1015 i32 0 >/dev/null 2>&1
        return
    fi

    matrix_args=$(awk -v r="$r" -v g="$g" -v b="$b" -v s="$sat" 'BEGIN {
        rf = r / 100.0; gf = g / 100.0; bf = b / 100.0; sf = s / 100.0;
        sr = (1.0 - sf) * 0.2126;
        sg = (1.0 - sf) * 0.7152;
        sb = (1.0 - sf) * 0.0722;
        printf "f %.4f f %.4f f %.4f f 0.0 f %.4f f %.4f f %.4f f 0.0 f %.4f f %.4f f %.4f f 0.0 f 0.0 f 0.0 f 0.0 f 1.0",
            (sr + sf) * rf, sr * gf, sr * bf,
            sg * rf, (sg + sf) * gf, sg * bf,
            sb * rf, sb * gf, (sb + sf) * bf
    }')

    # shellcheck disable=SC2086
    service call SurfaceFlinger 1015 i32 1 $matrix_args >/dev/null 2>&1
}

# 2. Touch Latency & Pointer Sensitivity (Adaptasi Project Raco Rshoot)
apply_touch_sensitivity() {
    profile="$1"
    ptr_speed=$(get_cfg "pointer_speed" "0")

    TPD_DEB="/sys/module/tpd/parameters/tpd_em_debounce_time"
    TPD_DEB0="/sys/module/tpd/parameters/tpd_em_debounce_time0"
    backup_node "$TPD_DEB" "tpd_deb"
    backup_node "$TPD_DEB0" "tpd_deb0"

    settings put system pointer_speed "$ptr_speed" >/dev/null 2>&1

    if [ "$profile" = "gaming" ] || [ "$profile" = "performance" ]; then
        write_node "1" "/proc/perfmgr/tchbst/user/usrtch"
        write_node "0" "$TPD_DEB"
        write_node "0" "$TPD_DEB0"
        write_node "1" "/proc/touchpanel/game_switch_enable"
        write_node "0" "/proc/touchpanel/oplus_tp_limit_enable"
        write_node "1" "/proc/touchpanel/oplus_tp_direction"
        write_node "1" "/sys/devices/virtual/touch/touch_dev/bump_sample_rate"
        write_node "1" "/dev/cpuctl/top-app/cpu.uclamp.latency_sensitive"
        write_node "25" "/dev/cpuctl/top-app/cpu.uclamp.min"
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