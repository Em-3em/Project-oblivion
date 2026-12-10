#!/system/bin/sh
ui_print "*****************************************"
ui_print "      Installing Project Oblivion        "
ui_print "*****************************************"

CONF_DIR="/data/adb/project_oblivion"
mkdir -p "$CONF_DIR"

if [ ! -f "$CONF_DIR/gamelist.txt" ]; then
    echo "# Daftar game otomatis & manual (Project Oblivion)" > "$CONF_DIR/gamelist.txt"
fi

if [ ! -f "$CONF_DIR/blacklist.txt" ]; then
    cat << 'EOF' > "$CONF_DIR/blacklist.txt"
# Masukkan package name di bawah ini jika ada aplikasi yang salah terdeteksi sebagai game
EOF
fi

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/tweak.sh" 0 0 0755

if [ "$BOOTMODE" = "true" ]; then
    ui_print "- Memindai game yang terpasang di perangkat..."
    . "$MODPATH/tweak.sh"
    scan_installed_games
    COUNT=$(grep -vcE '^\s*#|^\s*$' "$CONF_DIR/gamelist.txt" 2>/dev/null)
    ui_print "- Ditemukan $COUNT game & disimpan ke gamelist.txt"
fi

ui_print "- Instalasi Project Oblivion selesai! Reboot perangkat."