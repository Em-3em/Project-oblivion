#!/bin/sh
# Rakit zip modul. Pakai:
#   sh scripts/package.sh <oblivd-arm64> <oblivd-arm32> <threadpinner-arm64> <threadpinner-arm32> [output.zip]
# Contoh (CI): sh scripts/package.sh build/arm64-v8a/oblivd build/armeabi-v7a/oblivd build/arm64-v8a/oblivion_threadpinner build/armeabi-v7a/oblivion_threadpinner
set -e
A64=$1; A32=$2; P64=$3; P32=$4
[ -f "$A64" ] && [ -f "$A32" ] && [ -f "$P64" ] && [ -f "$P32" ] || { echo "pemakaian: $0 <oblivd-arm64> <oblivd-arm32> <threadpinner-arm64> <threadpinner-arm32> [out.zip]"; exit 2; }
ROOT=$(cd "$(dirname "$0")/.." && pwd)
VER=$(grep '^version=' "$ROOT/module/module.prop" | cut -d= -f2)
OUT=${5:-$ROOT/dist/Project-Oblivion-$VER.zip}
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT

cp -r "$ROOT/module/." "$STAGE/"
mkdir -p "$STAGE/bin/arm64-v8a" "$STAGE/bin/armeabi-v7a"
cp "$A64" "$STAGE/bin/arm64-v8a/oblivd"
cp "$A32" "$STAGE/bin/armeabi-v7a/oblivd"
cp "$P64" "$STAGE/bin/arm64-v8a/oblivion_threadpinner"
cp "$P32" "$STAGE/bin/armeabi-v7a/oblivion_threadpinner"
chmod 755 "$STAGE"/bin/*/oblivd "$STAGE"/bin/*/oblivion_threadpinner "$STAGE"/*.sh "$STAGE"/system/bin/oblivion_util

# pastikan tidak ada CRLF di script (merusak Magisk/KernelSU)
CR=$(printf '\r')
if grep -rlI "$CR" "$STAGE" >/dev/null 2>&1; then
    echo "ERROR: ada file dengan CRLF"; grep -rlI "$CR" "$STAGE"; exit 1
fi

mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"
(cd "$STAGE" && zip -qr9 "$OUT" .)
echo "Dibuat: $OUT"
unzip -l "$OUT" | tail -n +4 | awk '{print $4}' | grep -E '^(module.prop|apply.sh|service.sh|customize.sh|bin/)' 
