#!/bin/sh
set -eu
BIN=${1:-build/oblivion_threadpinner}
[ -x "$BIN" ] || { echo "binary tidak ada: $BIN"; exit 2; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
make_case(){
 name=$1; policy=$2; freqs=$3; parts=$4; expected=$5
 R="$T/$name"; mkdir -p "$R/sys/devices/system/cpu/cpufreq" "$R/proc"
 printf '0-%s\n' "$(( $(echo "$parts" | awk -F, '{print NF}') - 1 ))" > "$R/sys/devices/system/cpu/online"
 : > "$R/proc/cpuinfo"
 i=0; oldifs=$IFS; IFS=','; for part in $parts; do printf 'processor : %s\nCPU part : 0x%s\n' "$i" "$part" >> "$R/proc/cpuinfo"; i=$((i+1)); done; IFS=$oldifs
 # policy entries: semicolon-separated cpu-list/frequency pairs
 idx=0; oldifs=$IFS; IFS=';'; for item in $policy; do cpus=${item%:*}; freq=${item#*:}; mkdir -p "$R/sys/devices/system/cpu/cpufreq/policy$idx"; echo "$cpus" > "$R/sys/devices/system/cpu/cpufreq/policy$idx/related_cpus"; echo "$freq" > "$R/sys/devices/system/cpu/cpufreq/policy$idx/cpuinfo_max_freq"; idx=$((idx+1)); done; IFS=$oldifs
 out=$("$BIN" --root "$R" --plan)
 echo "$out" | grep -q "$expected" || { echo "FAIL $name expected $expected got: $out"; exit 1; }
 echo "ok - $name"
}
# A53= d03, A55=d05, A78=d41, A76=d0b
make_case equal8 '0-7:1800000' '' 'd03,d03,d03,d03,d03,d03,d03,d03' 'pinning=disabled'
make_case split44 '0 1 2 3:1800000;4 5 6 7:2400000' '' 'd03,d03,d03,d03,d41,d41,d41,d41' 'main_render=4,5,6,7'
make_case split62 '0-5:1800000;6-7:2400000' '' 'd05,d05,d05,d05,d05,d05,d41,d41' 'main_render=6,7'
make_case split431 '0-3:1800000;4-6:2400000;7:2800000' '' 'd05,d05,d05,d05,d41,d41,d41,d41' 'main_render=4,5,6,7'
make_case split134 '0:2800000;1-3:2400000;4-7:1800000' '' 'd41,d41,d41,d41,d05,d05,d05,d05' 'main_render=0,1,2,3'
make_case allbig '0-3:2200000;4-7:2800000' '' 'd41,d41,d41,d41,d41,d41,d41,d41' 'main_render=4,5,6,7'
echo 'SEMUA TES TOPOLOGI LULUS'
