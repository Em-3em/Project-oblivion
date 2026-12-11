#!/system/bin/sh
CONF_DIR=/data/adb/project_oblivion
MODDIR=${0%/*}
. "$MODDIR/lib/core.sh"
. "$MODDIR/lib/thermal.sh"
thermal_restore
rm -rf "$CONF_DIR"