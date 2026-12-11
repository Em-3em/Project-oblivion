#!/bin/sh
# Tes oblivd dengan filesystem palsu. Pakai: sh tests/test_oblivd.sh build/oblivd
BIN=${1:-build/oblivd}
[ -x "$BIN" ] || { echo "binary $BIN tidak ada"; exit 2; }
BIN=$(cd "$(dirname "$BIN")" && pwd)/$(basename "$BIN")

T=$(mktemp -d)
trap 'kill $DPID 2>/dev/null; rm -rf "$T"' EXIT
ROOT=$T/root
MOD=$T/mod
CONF=$T/conf
CALLS=$CONF/calls.log
mkdir -p "$ROOT/dev/cpuctl/top-app" "$ROOT/proc" "$ROOT/sys/class/leds/lcd-backlight" \
         "$ROOT/data/system" "$MOD" "$CONF"

# apply.sh palsu: hanya mencatat argumen
cat > "$MOD/apply.sh" <<EOF
#!/bin/sh
echo "\$1 \$2 \$3" | sed 's/ *\$//' >> "$CALLS"
EOF

printf 'mode=auto\n' > "$CONF/config.prop"
printf '# daftar\ncom.game.test\n' > "$CONF/gamelist.txt"
echo 100 > "$ROOT/sys/class/leds/lcd-backlight/brightness"

mkproc() { # pid cmdline
    mkdir -p "$ROOT/proc/$1"
    printf '%s\0' "$2" > "$ROOT/proc/$1/cmdline"
}
mkproc 111 com.android.launcher
mkproc 222 com.game.test:render
echo 111 > "$ROOT/dev/cpuctl/top-app/cgroup.procs"

fail=0
expect() { # deskripsi pola
    if grep -qx "$2" "$CALLS" 2>/dev/null; then
        echo "ok   - $1"
    else
        echo "GAGAL - $1 (butuh baris: '$2')"; fail=1
    fi
}
count() { grep -cx "$1" "$CALLS" 2>/dev/null; }

"$BIN" --moddir "$MOD" --conf-dir "$CONF" --root "$ROOT" --sh /bin/sh \
       --interval-ms 40 --pin-interval-ms 200 --ticks 400 &
DPID=$!

step() { sleep 0.4; }

# 1. awal: init + balance
step
expect "init dijalankan" "init"
expect "tanpa game -> balance" "profile balance"

# 2. game masuk top-app (nama proses dengan sufiks :render)
printf '111\n222\n' > "$ROOT/dev/cpuctl/top-app/cgroup.procs"
step
expect "game terdeteksi -> gaming" "profile gaming com.game.test"

# 3. re-pin periodik
step
expect "pin berkala saat gaming" "pin com.game.test"

# 4. game keluar -> balance (dengan debounce)
echo 111 > "$ROOT/dev/cpuctl/top-app/cgroup.procs"
step
expect "game keluar -> balance lagi" "profile balance"
n=$(count "profile gaming com.game.test"); [ "$n" = 1 ] || { echo "GAGAL - gaming terpanggil $n kali (harusnya 1)"; fail=1; }

# 5. mode manual: config berubah -> config + profile performance
printf 'mode=performance\n' > "$CONF/config.prop"
step
expect "config berubah -> apply.sh config" "config"
expect "mode manual performance" "profile performance"

# 6. kembali auto, layar mati -> powersave
printf 'mode=auto\n' > "$CONF/config.prop"
step
echo 0 > "$ROOT/sys/class/leds/lcd-backlight/brightness"
step
expect "layar mati -> powersave" "profile powersave"

# 7. mode tidak valid -> diperlakukan auto
echo 100 > "$ROOT/sys/class/leds/lcd-backlight/brightness"
printf 'mode=ngawur\n' > "$CONF/config.prop"
step
n=$(count "profile ngawur"); [ "$n" = 0 ] || { echo "GAGAL - mode ngawur diteruskan"; fail=1; }

# 8. tanpa cgroup top-app: tidak crash (cadangan dumpsys kosong di host)
rm -f "$ROOT/dev/cpuctl/top-app/cgroup.procs"
step
kill -0 $DPID 2>/dev/null && echo "ok   - tetap hidup tanpa cgroup top-app" || { echo "GAGAL - daemon mati"; fail=1; }

# 9. instance kedua ditolak selama yang pertama hidup
"$BIN" --moddir "$MOD" --conf-dir "$CONF" --root "$ROOT" --sh /bin/sh --ticks 1 2>/dev/null
[ $? -eq 1 ] && echo "ok   - instance kedua ditolak" || { echo "GAGAL - instance kedua jalan"; fail=1; }

# 10. SIGTERM -> berhenti bersih + pidfile hilang
kill -TERM $DPID
wait $DPID 2>/dev/null
[ -f "$CONF/oblivd.pid" ] && { echo "GAGAL - pidfile tersisa"; fail=1; } || echo "ok   - berhenti bersih saat SIGTERM"

echo "--- calls.log:"; cat "$CALLS"
[ $fail -eq 0 ] && echo "SEMUA TES LULUS" || echo "ADA TES GAGAL"
exit $fail
