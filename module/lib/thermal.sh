#!/system/bin/sh
# Opsi "thermal gas" saat gaming, dengan failsafe suhu.
# Yang dimatikan: service thermal userspace, PPM_POLICY_THERMAL, override thermalservice.
# TIDAK disentuh: thermal_zone kernel (shutdown darurat), proteksi charger, sensor, file vendor.

R="$OBLIVION_ROOT"                       # prefix untuk tes; kosong di HP
TH_STATE="$CONF_DIR/thermal.state"       # ada = thermal sedang dimatikan
TH_TRIP="$CONF_DIR/thermal.tripped"      # ada = failsafe kena, tahan sampai keluar game

# num <nilai> <default> <min> <max>
num() {
    n="$1"
    case "$n" in ''|*[!0-9]*) n="$2" ;; esac
    [ "$n" -lt "$3" ] && n="$3"
    [ "$n" -gt "$4" ] && n="$4"
    echo "$n"
}

batt_limit() { num "$(get_cfg thermal_batt_max 48)" 48 40 50; }
cpu_limit()  { num "$(get_cfg thermal_cpu_max 95)" 95 70 100; }

# Suhu baterai dalam derajat C; kosong kalau tidak terbaca
batt_temp() {
    t=$(cat "$R/sys/class/power_supply/battery/temp" 2>/dev/null)
    case "$t" in ''|*[!0-9]*) return ;; esac
    echo $((t / 10))
}

# Suhu CPU/SoC tertinggi dalam derajat C; kosong kalau tidak terbaca
cpu_temp() {
    max=""
    for z in "$R"/sys/class/thermal/thermal_zone*; do
        case "$(cat "$z/type" 2>/dev/null)" in
            *cpu*|*CPU*|soc_max|soc-thermal|soc_thermal) ;;
            *) continue ;;
        esac
        t=$(cat "$z/temp" 2>/dev/null)
        case "$t" in ''|*[!0-9]*) continue ;; esac
        t=$((t / 1000))
        [ "$t" -le 0 ] || [ "$t" -gt 150 ] && continue
        [ -z "$max" ] || [ "$t" -gt "$max" ] && max="$t"
    done
    echo "$max"
}

# thermal_safe <margin>: 0 kalau KEDUA suhu terbaca dan di bawah batas - margin
thermal_safe() {
    b=$(batt_temp); c=$(cpu_temp)
    [ -n "$b" ] && [ -n "$c" ] || return 1
    [ "$b" -lt $(($(batt_limit) - $1)) ] && [ "$c" -lt $(($(cpu_limit) - $1)) ]
}

thermal_disable() {
    [ -f "$TH_STATE" ] && return 0
    : > "$TH_STATE"
    for svc in $(getprop 2>/dev/null | sed -n 's/^\[init\.svc\.\([^]]*thermal[^]]*\)\]: \[running\]$/\1/p'); do
        case "$svc" in *hal*) continue ;; esac
        echo "svc $svc" >> "$TH_STATE"
        stop "$svc" >/dev/null 2>&1
    done
    ppm="$R/proc/ppm/policy_status"
    if [ -f "$ppm" ]; then
        idx=$(sed -n 's/^\[\([0-9]*\)\] PPM_POLICY_THERMAL: enabled.*/\1/p' "$ppm")
        if [ -n "$idx" ]; then
            echo "ppm $idx" >> "$TH_STATE"
            echo "$idx 0" > "$ppm" 2>/dev/null
        fi
    fi
    cmd thermalservice override-status 0 >/dev/null 2>&1
    log_msg "[THERMAL] DIMATIKAN (batas: baterai $(batt_limit)C, CPU $(cpu_limit)C)"
}

thermal_restore() {
    [ -f "$TH_STATE" ] || return 0
    while read -r kind arg; do
        case "$kind" in
            svc) start "$arg" >/dev/null 2>&1 ;;
            ppm) echo "$arg 1" > "$R/proc/ppm/policy_status" 2>/dev/null ;;
        esac
    done < "$TH_STATE"
    cmd thermalservice reset >/dev/null 2>&1
    rm -f "$TH_STATE"
    log_msg "[THERMAL] dinyalakan lagi"
}

# Satu pemeriksaan. Return 1 = loop penjaga harus berhenti.
thermal_check() {
    [ -f "$TH_STATE" ] || return 1
    if ! pidof oblivd >/dev/null 2>&1; then
        log_msg "[THERMAL] oblivd mati, thermal dipulihkan"
        thermal_restore
        return 1
    fi
    if ! thermal_safe 0; then
        log_msg "[THERMAL] FAILSAFE: baterai=$(batt_temp)C cpu=$(cpu_temp)C"
        : > "$TH_TRIP"
        thermal_restore
        return 1
    fi
    return 0
}

# Penjaga jalan terpisah dari daemon supaya tetap bekerja kalau daemon mati.
# Hanya satu penjaga: yang lama keluar begitu token berganti.
thermal_guard_loop() {
    while [ "$(cat "$CONF_DIR/thermal.guard" 2>/dev/null)" = "$1" ]; do
        thermal_check || break
        sleep 5
    done
}

thermal_on_gaming() {
    if [ "$(get_cfg thermal_off 0)" != "1" ]; then
        thermal_restore
        return 0
    fi
    [ -f "$TH_TRIP" ] && return 0
    [ -f "$TH_STATE" ] && return 0
    if ! thermal_safe 3; then
        log_msg "[THERMAL] tetap aktif: suhu terlalu tinggi atau sensor tidak terbaca (baterai=$(batt_temp) cpu=$(cpu_temp))"
        return 0
    fi
    thermal_disable
    token="$$-$(date +%s)"
    echo "$token" > "$CONF_DIR/thermal.guard"
    thermal_guard_loop "$token" </dev/null >/dev/null 2>&1 &
}

thermal_leave_gaming() {
    rm -f "$TH_TRIP"
    thermal_restore
}
