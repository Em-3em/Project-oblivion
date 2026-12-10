#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/tweak.sh"

while [ "$(getprop sys.boot_completed)" != "1" ]; do
    sleep 5
done

GAMELIST="$CONF_DIR/gamelist.txt"
PKG_LIST_SYS="/data/system/packages.list"

CURRENT_MODE="none"
ACTIVE_PKG=""
ACTIVE_ENGINE=""
PIN_COUNTER=0
SCAN_COUNTER=0
LAST_PKG_MTIME=""

: > "$LOG_FILE"
log_msg "Project Oblivion daemon dimulai (Big Core Mask: 0x$BIG_MASK)"

scan_installed_games
LAST_PKG_MTIME=$(stat -c %Y "$PKG_LIST_SYS" 2>/dev/null)

enter_balance_mode
CURRENT_MODE="balance"

while true; do
    SCAN_COUNTER=$((SCAN_COUNTER + 1))
    if [ "$SCAN_COUNTER" -ge 5 ]; then
        CUR_PKG_MTIME=$(stat -c %Y "$PKG_LIST_SYS" 2>/dev/null)
        if [ -n "$CUR_PKG_MTIME" ] && [ "$CUR_PKG_MTIME" != "$LAST_PKG_MTIME" ]; then
            log_msg "[WATCHER] Perubahan paket terdeteksi, memindai game baru..."
            scan_installed_games
            LAST_PKG_MTIME="$CUR_PKG_MTIME"
        fi
        SCAN_COUNTER=0
    fi

    SCREEN_ON=$(dumpsys power 2>/dev/null | grep -E "mWakefulness=Awake|Display Power: state=ON")

    if [ -n "$SCREEN_ON" ]; then
        TOP_WINDOW=$(dumpsys window 2>/dev/null | grep -E "mCurrentFocus|mFocusedApp" | head -n 1)
        FOUND_PKG=""

        if [ -f "$GAMELIST" ]; then
            while IFS= read -r pkg; do
                pkg=$(echo "$pkg" | tr -d ' \r\n')
                [ -z "$pkg" ] && continue
                case "$pkg" in \#*) continue ;; esac

                case "$TOP_WINDOW" in
                    *"$pkg"*)
                        FOUND_PKG="$pkg"
                        break
                        ;;
                esac
            done < "$GAMELIST"
        fi

        if [ -n "$FOUND_PKG" ]; then
            if [ "$CURRENT_MODE" != "game" ] || [ "$ACTIVE_PKG" != "$FOUND_PKG" ]; then
                ACTIVE_PKG="$FOUND_PKG"
                ACTIVE_ENGINE=$(enter_game_mode "$ACTIVE_PKG")
                CURRENT_MODE="game"
                PIN_COUNTER=0
            else
                PIN_COUNTER=$((PIN_COUNTER + 1))
                if [ "$PIN_COUNTER" -ge 3 ]; then
                    pin_heavy_threads "$ACTIVE_PKG" "$ACTIVE_ENGINE"
                    PIN_COUNTER=0
                fi
            fi
        else
            if [ "$CURRENT_MODE" != "balance" ]; then
                enter_balance_mode
                CURRENT_MODE="balance"
                ACTIVE_PKG=""
                ACTIVE_ENGINE=""
            fi
        fi
    else
        if [ "$CURRENT_MODE" != "balance" ]; then
            enter_balance_mode
            CURRENT_MODE="balance"
            ACTIVE_PKG=""
            ACTIVE_ENGINE=""
        fi
    fi

    sleep 3
done