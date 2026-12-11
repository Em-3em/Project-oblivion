#!/system/bin/sh
ui_print "*****************************************"
ui_print "     Installing Project Oblivion v2.0    "
ui_print "*****************************************"

CONF_DIR="/data/adb/project_oblivion"
mkdir -p "$CONF_DIR"

if [ ! -f "$CONF_DIR/config.prop" ]; then
    cat << 'EOF' > "$CONF_DIR/config.prop"
mode=auto
ram_lock=0
lite_mode=0
auto_dnd=0
kill_bg=0
auto_scan=1
io_sched=default
zram_algo=default
zram_size_mb=0
color_r=100
color_g=100
color_b=100
color_sat=100
pointer_speed=0
EOF
fi

[ ! -f "$CONF_DIR/gamelist.txt" ] && echo "# Daftar game otomatis & manual" > "$CONF_DIR/gamelist.txt"
[ ! -f "$CONF_DIR/blacklist.txt" ] && echo "# Aplikasi non-game yang dikecualikan" > "$CONF_DIR/blacklist.txt"

if [ ! -f "$CONF_DIR/whitelist.txt" ]; then
    cat << 'EOF' > "$CONF_DIR/whitelist.txt"
com.termux
com.whatsapp
com.android.systemui
me.bmax.apatch
me.weishu.kernelsu
com.topjohnwu.magisk
EOF
fi

unzip -o "$ZIPFILE" 'webroot/*' -d "$MODPATH" >&2
set_perm_recursive "$MODPATH/webroot" 0 0 0755 0644

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm_recursive "$MODPATH/lib" 0 0 0755 0755
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
set_perm "$MODPATH/system/bin/oblivion_util" 0 0 0755

if [ "$BOOTMODE" = "true" ]; then
    ui_print "- Mendeteksi hardware & memindai game terpasang..."
    for f in "$MODPATH"/lib/*.sh; do . "$f"; done
    scan_installed_games
    COUNT=$(grep -vcE '^\s*#|^\s*$' "$CONF_DIR/gamelist.txt" 2>/dev/null)
    ui_print "- SoC terdeteksi: $SOC_NAME | Ditemukan $COUNT game"
fi

ui_print "- Instalasi selesai! Reboot perangkat."