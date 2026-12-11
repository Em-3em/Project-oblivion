#!/system/bin/sh
MODDIR=${0%/*}
CONF_DIR="/data/adb/project_oblivion"

while [ "$(getprop sys.boot_completed)" != "1" ]; do
    sleep 5
done
sleep 5

mkdir -p "$CONF_DIR"
# oblivd menjalankan `apply.sh init` sendiri saat mulai, lalu mengatur profil.
nohup "$MODDIR/bin/oblivd" --moddir "$MODDIR" --conf-dir "$CONF_DIR" \
    >/dev/null 2>&1 &
