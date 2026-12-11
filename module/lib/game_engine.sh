#!/system/bin/sh

set_dnd() {
    [ "$(get_cfg "auto_dnd" "0")" = "1" ] || return
    if [ "$1" = "1" ]; then
        cmd notification set_dnd priority >/dev/null 2>&1
    else
        cmd notification set_dnd off >/dev/null 2>&1
    fi
}

kill_background_apps() {
    [ "$(get_cfg "kill_bg" "0")" = "1" ] || return
    active_pkg="$1"
    WHITELIST="$CONF_DIR/whitelist.txt"
    GAMELIST="$CONF_DIR/gamelist.txt"

    am kill-all >/dev/null 2>&1
    killed=0
    for line in $(pm list packages -3 2>/dev/null); do
        pkg=${line#package:}
        pkg=$(echo "$pkg" | tr -d ' \r\n')
        [ -z "$pkg" ] && continue
        [ "$pkg" = "$active_pkg" ] && continue
        grep -Fxq "$pkg" "$WHITELIST" 2>/dev/null && continue
        grep -Fxq "$pkg" "$GAMELIST" 2>/dev/null && continue

        if pidof "$pkg" >/dev/null 2>&1; then
            am force-stop "$pkg" >/dev/null 2>&1
            killed=$((killed + 1))
        fi
    done
    [ "$killed" -gt 0 ] && log_msg "[BG-KILLER] Menghentikan $killed aplikasi latar belakang"
}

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

pin_heavy_threads() {
    pkg="$1"
    engine="$2"
    helper="$MODDIR/system/bin/oblivion_threadpinner"
    [ -x "$helper" ] || { log_msg "ThreadPinner: helper belum tersedia"; return 0; }

    # Jangan renice proses sistem/game secara agresif. Helper hanya memilih
    # thread engine yang aktif dan menerapkan affinity pada core online.
    pinned=0
    for pid in $(pidof "$pkg" 2>/dev/null); do
        case "$pid" in ''|*[!0-9]*) continue ;; esac
        [ -d "/proc/$pid/task" ] || continue
        "$helper" --pid "$pid" --engine "$engine" >> "$LOG_FILE" 2>&1
        rc=$?
        [ "$rc" -eq 0 ] && pinned=$((pinned + 1))
    done
    log_msg "ThreadPinner: $pkg engine=$engine proses=$pinned"
}

scan_installed_games() {
    [ "$(get_cfg "auto_scan" "1")" = "1" ] || return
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
            log_msg "[AUTO-SCAN] Game ditambahkan: $pkg"
            added=$((added + 1))
        fi
    done
}