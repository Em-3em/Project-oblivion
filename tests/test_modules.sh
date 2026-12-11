#!/bin/sh
# Tes lib shell (thermal, renderer, jaringan) dengan filesystem & perintah palsu.
REPO=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export OBLIVION_ROOT="$T/root" OBLIVION_CONF_DIR="$T/conf" FAKE="$T"
mkdir -p "$T/bin" "$T/conf" "$T/root/proc/ppm" "$T/root/sys/class/power_supply/battery" \
    "$T/root/sys/class/thermal/thermal_zone0" "$T/root/proc/sys/net/ipv4"
stub() { printf '#!/bin/sh\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
stub getprop 'if [ -n "$1" ]; then cat "$FAKE/prop" 2>/dev/null; else printf "[init.svc.thermal_manager]: [running]\n[init.svc.vendor.thermal-hal-2-0]: [running]\n[init.svc.thermald]: [stopped]\n"; fi'
stub setprop 'echo "$2" > "$FAKE/prop"'
stub stop 'echo "stop $1" >> "$FAKE/calls"'
stub start 'echo "start $1" >> "$FAKE/calls"'
stub cmd ':'
stub pidof '[ -f "$FAKE/daemon_dead" ] && exit 1; echo 1'
stub sleep 'exec /bin/sleep 0.1'
PATH="$T/bin:$PATH"

. "$REPO/module/lib/core.sh"; . "$REPO/module/lib/thermal.sh"; . "$REPO/module/lib/extras.sh"

fail=0
check() { if eval "$2"; then echo "ok   - $1"; else echo "GAGAL - $1"; fail=1; fi; }
cfg() { printf '%s\n' "$@" > "$T/conf/config.prop"; }
temps() { echo "$1" > "$T/root/sys/class/power_supply/battery/temp"; echo "$2" > "$T/root/sys/class/thermal/thermal_zone0/temp"; }
ppm() { cat "$T/root/proc/ppm/policy_status"; }
reset() { rm -f "$T/calls" "$TH_STATE" "$TH_TRIP" "$T/daemon_dead" "$T/conf/thermal.guard"
          echo '[4] PPM_POLICY_THERMAL: enabled' > "$T/root/proc/ppm/policy_status"; }
echo mtktscpu > "$T/root/sys/class/thermal/thermal_zone0/type"

reset; temps 350 50000; cfg thermal_off=0; thermal_on_gaming
check "default: thermal tidak disentuh" '[ ! -f "$TH_STATE" ] && [ ! -f "$T/calls" ]'

reset; temps 350 50000; cfg thermal_off=1; thermal_disable
check "service thermal dihentikan, HAL tidak" 'grep -qx "stop thermal_manager" "$T/calls" && ! grep -q hal "$T/calls" && ! grep -q "thermald$" "$T/calls"'
check "PPM thermal dimatikan" '[ "$(ppm)" = "4 0" ]'
thermal_restore
check "restore menyalakan lagi" 'grep -qx "start thermal_manager" "$T/calls" && [ "$(ppm)" = "4 1" ] && [ ! -f "$TH_STATE" ]'

reset; temps 460 50000; cfg thermal_off=1; thermal_on_gaming
check "sudah panas (46C): tidak dimatikan" '[ ! -f "$TH_STATE" ]'

reset; temps 350 50000; rm "$T/root/sys/class/thermal/thermal_zone0/temp"; thermal_on_gaming
check "sensor CPU tidak terbaca: tidak dimatikan" '[ ! -f "$TH_STATE" ]'

reset; temps 350 50000; cfg thermal_off=1; thermal_disable; temps 350 96000; thermal_check
check "failsafe CPU memulihkan & mengunci" '[ ! -f "$TH_STATE" ] && [ -f "$TH_TRIP" ]'
temps 350 50000; thermal_on_gaming
check "setelah failsafe tidak dimatikan lagi di sesi yang sama" '[ ! -f "$TH_STATE" ]'
thermal_leave_gaming
check "keluar game membuka kunci" '[ ! -f "$TH_TRIP" ]'

reset; temps 480 50000; thermal_disable; thermal_check
check "failsafe baterai 48C" '[ ! -f "$TH_STATE" ]'

reset; temps 350 50000; cfg thermal_off=1 thermal_batt_max=99; temps 505 50000
check "batas baterai dijepit maksimal 50C" '[ "$(batt_limit)" = 50 ] && ! thermal_safe 0'

reset; temps 350 50000; thermal_disable; : > "$T/daemon_dead"; thermal_check
check "daemon mati: thermal dipulihkan" '[ ! -f "$TH_STATE" ]'

reset; temps 350 50000; cfg thermal_off=1; thermal_on_gaming
temps 350 99000; /bin/sleep 1
check "loop penjaga bekerja sendiri" '[ ! -f "$TH_STATE" ] && [ -f "$TH_TRIP" ]'

echo skiavk > "$T/prop"; cfg renderer=skiagl; apply_renderer
check "renderer skiagl" '[ "$(cat "$T/prop")" = skiagl ]'
cfg renderer=system; apply_renderer
check "renderer system memulihkan nilai awal" '[ "$(cat "$T/prop")" = skiavk ]'

C="$T/root/proc/sys/net/ipv4/tcp_congestion_control"
echo cubic > "$C"; echo "cubic bbr" > "$T/root/proc/sys/net/ipv4/tcp_available_congestion_control"
cfg net_tweak=1; apply_net_tuning gaming
check "bbr saat gaming" '[ "$(cat "$C")" = bbr ]'
apply_net_tuning balance
check "kembali ke cubic" '[ "$(cat "$C")" = cubic ]'

[ $fail -eq 0 ] && echo "SEMUA TES MODUL LULUS" || echo "ADA TES MODUL GAGAL"
exit $fail
