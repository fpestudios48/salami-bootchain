#!/bin/bash
. "$(dirname "$0")/salami-ssh-lib.sh"
SALAMI_SSH_OPTS=()
salami_ssh_opts_array SALAMI_SSH_OPTS
# salami-bench-arranque.sh — mide hitos de arranque del movil por SSH (solo lectura).
# Salida clave=valor: boot_id, kernel, http_s, init2_s, dropbear_s, salamid_s,
# sway_s, pipewire_s, waybar_s, ui_s.
# Uso: salami-bench-arranque.sh [--csv]
set -u
HOST=${SALAMI_SSH_HOST:-192.0.2.2}  # placeholder (TEST-NET-1); set SALAMI_SSH_HOST
PORT=${SALAMI_SSH_PORT:-2222}
KEY=${SALAMI_SSH_KEY:-$HOME/.ssh/salami_ed25519}
SSH=(ssh -F /dev/null -i "$KEY" -p "$PORT" "${SALAMI_SSH_OPTS[@]}" \
    -o BatchMode=yes -o ConnectTimeout=5 "root@$HOST")
CSV=0
[ "${1:-}" = "--csv" ] && CSV=1

OUT=$("${SSH[@]}" '
boot=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)
kernel=$(uname -r 2>/dev/null)
http=$(dmesg 2>/dev/null | awk "/rescate: http/ {print \$2; exit}" | sed "s/]//")
init2=$(dmesg 2>/dev/null | awk "/init2: arrancando/ {print \$2; exit}" | sed "s/]//")
dropbear=$(dmesg 2>/dev/null | awk "/init2: dropbear vivo/ {print \$2; exit}" | sed "s/]//")
printf "boot_id=%s\n" "$boot"
printf "kernel=%s\n" "$kernel"
printf "http_s=%s\n" "$http"
printf "init2_s=%s\n" "$init2"
printf "dropbear_s=%s\n" "$dropbear"
for p in salamid sway pipewire waybar salami-ui-bin; do
    pid=$(pidof "$p" 2>/dev/null | awk "{print \$1}")
    [ -n "$pid" ] || continue
    start=$(awk "{print int(\$22/100)}" "/proc/$pid/stat" 2>/dev/null)
    [ -n "$start" ] && printf "%s_start_s=%s\n" "$p" "$start"
done
') || { echo "ERROR: sin SSH al movil" >&2; exit 1; }

if [ "$CSV" = 1 ]; then
    echo "boot_id,kernel,http_s,init2_s,dropbear_s,salamid_s,sway_s,pipewire_s,waybar_s,ui_s"
    printf '%s\n' "$OUT" | awk -F= '
        { v[$1]=$2 }
        END { printf "%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n", v["boot_id"], v["kernel"], v["http_s"], v["init2_s"], v["dropbear_s"], v["salamid_start_s"], v["sway_start_s"], v["pipewire_start_s"], v["waybar_start_s"], v["salami-ui-bin_start_s"] }'
else
    printf '%s\n' "$OUT"
fi
