#!/system/bin/sh
# Renderer HWUI dan tweak jaringan.

# renderer: skiagl (default) | skiavk | system (biarkan bawaan ROM)
apply_renderer() {
    saved="$STATE_DIR/hwui_renderer"
    want=$(get_cfg renderer skiagl)
    case "$want" in
        skiagl|skiavk)
            [ -f "$saved" ] || getprop debug.hwui.renderer > "$saved"
            setprop debug.hwui.renderer "$want"
            log_msg "[RENDERER] $want (berlaku untuk app yang dibuka ulang)"
            ;;
        system)
            [ -f "$saved" ] || return 0
            setprop debug.hwui.renderer "$(cat "$saved")"
            rm -f "$saved"
            ;;
    esac
}

# net_tweak=1: pakai BBR saat gaming kalau kernel menyediakannya
apply_net_tuning() {
    base="$OBLIVION_ROOT/proc/sys/net/ipv4"
    cc="$base/tcp_congestion_control"
    [ -f "$cc" ] || return 0
    if [ "$1" = "gaming" ] && [ "$(get_cfg net_tweak 0)" = "1" ]; then
        grep -qw bbr "$base/tcp_available_congestion_control" 2>/dev/null || return 0
        backup_node "$cc" tcp_cc
        write_node bbr "$cc"
    else
        restore_node "$cc" tcp_cc
    fi
}
