#!/system/bin/sh
CONF_FILE="/data/adb/project_oblivion/config.prop"
[ -f "$CONF_FILE" ] || exit 1

CUR_MODE=$(grep '^mode=' "$CONF_FILE" | cut -d'=' -f2)
if [ "$CUR_MODE" = "auto" ]; then
    sed -i 's/^mode=.*/mode=performance/' "$CONF_FILE"
    echo "[Project Oblivion] Mode diubah ke: PERFORMANCE"
else
    sed -i 's/^mode=.*/mode=auto/' "$CONF_FILE"
    echo "[Project Oblivion] Mode diubah ke: AUTO"
fi