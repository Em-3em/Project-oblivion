#!/system/bin/sh
# Satu-satunya pintu penulisan node kernel. Dipanggil oleh oblivd:
#   apply.sh init                 deteksi hardware + zram + warna (sekali per boot)
#   apply.sh config               config.prop berubah: zram + warna
#   apply.sh profile <nama> [pkg] terapkan profil (gaming butuh pkg)
#   apply.sh pin <pkg>            pin ulang thread berat game aktif
#   apply.sh scan                 pindai game terpasang
case "$0" in */*) MODDIR=${0%/*} ;; *) MODDIR=. ;; esac
cmd="$1"
[ "$cmd" = "init" ] && OBLIVION_REDETECT=1

for module in "$MODDIR"/lib/*.sh; do
    . "$module"
done

case "$cmd" in
    init)
        ver=$(grep '^version=' "$MODDIR/module.prop" 2>/dev/null | cut -d= -f2)
        : > "$LOG_FILE"
        log_msg "Project Oblivion ${ver:-?} | SoC: $SOC_NAME | BigMask: 0x$BIG_MASK | MaxGPU: ${MAX_GPU_KHZ}kHz"
        thermal_leave_gaming   # sisa sesi sebelumnya (mis. daemon di-restart)
        apply_renderer
        scan_installed_games
        apply_zram_config
        apply_color_adjustment
        ;;
    config)
        apply_renderer
        apply_zram_config
        apply_color_adjustment
        ;;
    profile)
        case "$2" in
            gaming|performance|balance|powersave) apply_profile "$2" "$3" ;;
            *) log_msg "apply.sh: profil tidak dikenal '$2'"; exit 1 ;;
        esac
        ;;
    pin)
        [ -n "$2" ] && pin_heavy_threads "$2" "$(cat "$CONF_DIR/active_engine" 2>/dev/null)"
        ;;
    scan)
        scan_installed_games
        ;;
    *)
        echo "pemakaian: apply.sh init|config|profile <nama> [pkg]|pin <pkg>|scan" >&2
        exit 2
        ;;
esac
exit 0
