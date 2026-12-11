#!/system/bin/sh
# Penerapan satu profil. Dipanggil oleh apply.sh (yang dipanggil oblivd).

apply_profile() {
    profile="$1"
    pkg="$2"
    echo "$profile" > "$CONF_DIR/active_profile"

    if [ "$profile" = "gaming" ]; then
        pid=$(pidof "$pkg" 2>/dev/null | awk '{print $1}')
        engine=$(detect_game_engine "$pid")
        echo "$pkg" > "$CONF_DIR/active_game"
        echo "$engine" > "$CONF_DIR/active_engine"

        log_msg ">>> GAMING | Game: $pkg | Engine: $engine | RAMLock: $(get_cfg ram_lock 0) | Lite: $(get_cfg lite_mode 0)"

        kill_background_apps "$pkg"
        set_dnd "1"
        apply_mtk_ppm "gaming"
        apply_cpu_tuning "gaming"
        apply_manual_ram_lock "gaming"
        apply_gpu_tuning "gaming"
        apply_touch_sensitivity "gaming"
        apply_vm_io_tuning "gaming"
        apply_net_tuning "gaming"
        pin_heavy_threads "$pkg" "$engine"
        thermal_on_gaming
    else
        echo "None" > "$CONF_DIR/active_game"
        echo "-" > "$CONF_DIR/active_engine"

        sf_pid=$(pidof surfaceflinger 2>/dev/null)
        [ -n "$sf_pid" ] && renice -n -8 -p "$sf_pid" >/dev/null 2>&1

        thermal_leave_gaming
        apply_net_tuning "$profile"
        set_dnd "0"
        apply_mtk_ppm "$profile"
        apply_cpu_tuning "$profile"
        apply_manual_ram_lock "$profile"
        apply_gpu_tuning "$profile"
        apply_touch_sensitivity "$profile"
        apply_vm_io_tuning "$profile"
        log_msg "<<< PROFILE: $(echo "$profile" | tr 'a-z' 'A-Z')"
    fi
}
