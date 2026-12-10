#!/system/bin/sh
MODDIR=${0%/*}
for module in "$MODDIR"/lib/*.sh; do
    . "$module"
done

BOOT_COUNT_FILE="$CONF_DIR/boot_count"
IN_FLIGHT_FILE="$CONF_DIR/in_flight_tweak"
GAMELIST="$CONF_DIR/gamelist.txt"
PKG_LIST_SYS="/data/system/packages.list"

while [ "$(getprop sys.boot_completed)" != "1" ]; do
    sleep 5
done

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
        pin_heavy_threads "$pkg" "$engine"
        echo "$engine"
    else
        echo "None" > "$CONF_DIR/active_game"
        echo "-" > "$CONF_DIR/active_engine"

        sf_pid=$(pidof surfaceflinger 2>/dev/null)
        [ -n "$sf_pid" ] && renice -n -8 -p "$sf_pid" >/dev/null 2>&1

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

CURRENT_PROFILE="none"
ACTIVE_PKG=""
ACTIVE_ENGINE=""
PIN_COUNTER=0
SCAN_COUNTER=0
LAST_PKG_MTIME=""
LAST_CFG_MTIME=""

: > "$LOG_FILE"
log_msg "Project Oblivion v2.5 dimulai | SoC: $SOC_NAME | BigMask: 0x$BIG_MASK | MaxGPU: ${MAX_GPU_KHZ}kHz"

scan_installed_games
LAST_PKG_MTIME=$(stat -c %Y "$PKG_LIST_SYS" 2>/dev/null)
LAST_CFG_MTIME=$(stat -c %Y "$CONF_FILE" 2>/dev/null)

echo "1" > "$IN_FLIGHT_FILE"; sync
apply_zram_config
apply_color_adjustment
apply_profile "balance" ""
CURRENT_PROFILE="balance"

sleep 15
echo "0" > "$BOOT_COUNT_FILE"
echo "0" > "$IN_FLIGHT_FILE"
sync
log_msg "[ANTI-BOOTLOOP] Sistem stabil, proteksi boot di-reset."

while true; do
    CUR_CFG_MTIME=$(stat -c %Y "$CONF_FILE" 2>/dev/null)
    CFG_CHANGED=0
    if [ -n "$CUR_CFG_MTIME" ] && [ "$CUR_CFG_MTIME" != "$LAST_CFG_MTIME" ]; then
        LAST_CFG_MTIME="$CUR_CFG_MTIME"
        CFG_CHANGED=1
        apply_zram_config
        apply_color_adjustment
    fi

    SCAN_COUNTER=$((SCAN_COUNTER + 1))
    if [ "$SCAN_COUNTER" -ge 5 ]; then
        CUR_PKG_MTIME=$(stat -c %Y "$PKG_LIST_SYS" 2>/dev/null)
        if [ -n "$CUR_PKG_MTIME" ] && [ "$CUR_PKG_MTIME" != "$LAST_PKG_MTIME" ]; then
            scan_installed_games
            LAST_PKG_MTIME="$CUR_PKG_MTIME"
        fi
        SCAN_COUNTER=0
    fi

    USER_MODE=$(get_cfg "mode" "auto")
    SCREEN_ON=$(dumpsys power 2>/dev/null | grep -E "mWakefulness=Awake|Display Power: state=ON")

    if [ -z "$SCREEN_ON" ]; then
        TARGET="powersave"
        [ "$USER_MODE" != "auto" ] && TARGET="$USER_MODE"
        if [ "$CURRENT_PROFILE" != "$TARGET" ] || [ "$CFG_CHANGED" -eq 1 ]; then
            echo "1" > "$IN_FLIGHT_FILE"; sync
            apply_profile "$TARGET" ""
            CURRENT_PROFILE="$TARGET"
            ACTIVE_PKG=""; ACTIVE_ENGINE=""
        fi
    elif [ "$USER_MODE" != "auto" ]; then
        if [ "$CURRENT_PROFILE" != "$USER_MODE" ] || [ "$CFG_CHANGED" -eq 1 ]; then
            echo "1" > "$IN_FLIGHT_FILE"; sync
            apply_profile "$USER_MODE" ""
            CURRENT_PROFILE="$USER_MODE"
            ACTIVE_PKG=""; ACTIVE_ENGINE=""
        fi
    else
        TOP_WINDOW=$(dumpsys window 2>/dev/null | grep -E "mCurrentFocus|mFocusedApp|topResumedActivity" | head -n 2)
        FOUND_PKG=""

        if [ -f "$GAMELIST" ]; then
            while IFS= read -r pkg; do
                pkg=$(echo "$pkg" | tr -d ' \r\n')
                [ -z "$pkg" ] && continue
                case "$pkg" in \#*) continue ;; esac
                case "$TOP_WINDOW" in
                    *"$pkg"*) FOUND_PKG="$pkg"; break ;;
                esac
            done < "$GAMELIST"
        fi

        if [ -n "$FOUND_PKG" ]; then
            if [ "$CURRENT_PROFILE" != "gaming" ] || [ "$ACTIVE_PKG" != "$FOUND_PKG" ] || [ "$CFG_CHANGED" -eq 1 ]; then
                echo "1" > "$IN_FLIGHT_FILE"; sync
                ACTIVE_PKG="$FOUND_PKG"
                ACTIVE_ENGINE=$(apply_profile "gaming" "$ACTIVE_PKG")
                CURRENT_PROFILE="gaming"
                PIN_COUNTER=0
            else
                PIN_COUNTER=$((PIN_COUNTER + 1))
                if [ "$PIN_COUNTER" -ge 3 ]; then
                    pin_heavy_threads "$ACTIVE_PKG" "$ACTIVE_ENGINE"
                    PIN_COUNTER=0
                fi
            fi
        else
            if [ "$CURRENT_PROFILE" != "balance" ] || [ "$CFG_CHANGED" -eq 1 ]; then
                echo "1" > "$IN_FLIGHT_FILE"; sync
                apply_profile "balance" ""
                CURRENT_PROFILE="balance"
                ACTIVE_PKG=""; ACTIVE_ENGINE=""
            fi
        fi
    fi

    sleep 3

    if [ "$(sed 's/[^0-9]//g' "$IN_FLIGHT_FILE" 2>/dev/null)" = "1" ]; then
        echo "0" > "$IN_FLIGHT_FILE"
        sync
    fi
done