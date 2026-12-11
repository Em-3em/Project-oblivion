#!/system/bin/sh
MODDIR=${0%/*}
CONF_DIR="/data/adb/project_oblivion"
BOOT_COUNT_FILE="$CONF_DIR/boot_count"
IN_FLIGHT_FILE="$CONF_DIR/in_flight_tweak"
LOG_FILE="$CONF_DIR/daemon.log"

mkdir -p "$CONF_DIR"

COUNT=$(sed 's/[^0-9]//g' "$BOOT_COUNT_FILE" 2>/dev/null)
[ -z "$COUNT" ] && COUNT=0

IN_FLIGHT=$(sed 's/[^0-9]//g' "$IN_FLIGHT_FILE" 2>/dev/null)
[ -z "$IN_FLIGHT" ] && IN_FLIGHT=0

COUNT=$((COUNT + 1))
echo "$COUNT" > "$BOOT_COUNT_FILE"
sync

if [ "$COUNT" -ge 2 ] || [ "$IN_FLIGHT" -eq 1 ]; then
    echo "[$(date '+%H:%M:%S')] [ANTI-BOOTLOOP] Crash terdeteksi (boot=$COUNT, inflight=$IN_FLIGHT). Menonaktifkan module & masuk Recovery..." >> "$LOG_FILE"
    touch "$MODDIR/disable"
    echo "0" > "$BOOT_COUNT_FILE"
    echo "0" > "$IN_FLIGHT_FILE"
    sync
    reboot recovery
    exit 0
fi