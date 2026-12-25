#!/bin/bash
# android-measure-v4.sh — ventana de consumo Android:
#  - espera hasta 30 min a que el cable se quite de forma estable (3 lecturas);
#  - despierta la pantalla y mide current_now (mA) 10 min cada 5 s;
#  - espera replug (hasta 20 min) y vuelve solo a mainline (slot b) verificando.
# Vigia queda parado durante la ventana.
set -uo pipefail
export SALAMI_AGENT=0d0766df
R=${SALAMI_PROJECT_ROOT:-$(pwd)}
A=$R/_artifacts/android-consumo-2026-12-17-0d0766df
LOG=$A/medida-v4.log; CSV=$A/consumo-v4.csv; RES=$A/RESULTADO-consumo-v4.txt
exec >> "$LOG" 2>&1
W=$(cat "$A/wifi-adb.addr" 2>/dev/null)
echo "======== $(date -Is) medida v4; W=$W"
printf 'epoch,iso,usb,ac,status,current_now,current_average,level,temp,wake\n' > "$CSV"
getw() {
  timeout 8 adb -s "$W" shell 'echo "usb=$(cmd battery get usb) ac=$(cmd battery get ac) st=$(cmd battery get status) cn=$(cmd battery get current_now) ca=$(cmd battery get current_average) lv=$(cmd battery get level) tp=$(cmd battery get temp) wk=$(dumpsys power 2>/dev/null | grep -m1 mWakefulness= | sed "s/.*mWakefulness=//")"' 2>/dev/null | tr -d '\r'
}
p() { printf '%s\n' "$1" | tr ' ' '\n' | sed -n "s/^$2=//p" | head -1; }
is_true() { case "${1:-}" in 1|true|True|TRUE) return 0;; *) return 1;; esac; }
is_false() { case "${1:-}" in 0|false|False|FALSE) return 0;; *) return 1;; esac; }

echo "esperando cable fuera estable (hasta 2 h)..."
STABLE=0; DOWN=0
for i in $(seq 1 3600); do
  ROW=$(getw); U=$(p "$ROW" usb); AC=$(p "$ROW" ac)
  if is_false "$U" && is_false "$AC"; then DOWN=$((DOWN+1)); else DOWN=0; fi
  if [ "$DOWN" -ge 3 ]; then STABLE=1; break; fi
  sleep 2
done
if [ "$STABLE" != 1 ]; then echo "TIMEOUT esperando cable fuera; no se mide"; exit 3; fi
echo "cable fuera estable $(date -Is)"

# despertar pantalla, quitar keyguard y reaplicar brillo/estado
timeout 8 adb -s "$W" shell 'input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard; settings put system screen_brightness_mode 0; settings put system screen_brightness 153; settings put system screen_off_timeout 3600000; settings put global window_animation_scale 0; settings put global transition_animation_scale 0; settings put global animator_duration_scale 0; input keyevent KEYCODE_HOME' >/dev/null 2>&1
sleep 3
ROW=$(getw); echo "inicio: $ROW"
T0=$(date +%s); DUR=${SALAMI_ON_S:-600}
USB_BACK=0; INVALID=0; N=0
for i in $(seq 1 $((DUR/5))); do
  E=$(date +%s); [ $((E-T0)) -ge "$DUR" ] && break
  ROW=$(getw); U=$(p "$ROW" usb); AC=$(p "$ROW" ac); ST=$(p "$ROW" st); CN=$(p "$ROW" cn); CA=$(p "$ROW" ca); LV=$(p "$ROW" lv); TP=$(p "$ROW" tp); WK=$(p "$ROW" wk)
  printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' "$E" "$(date -Is)" "$U" "$AC" "$ST" "$CN" "$CA" "$LV" "$TP" "$WK" >> "$CSV"
  N=$((N+1))
  if is_true "$U" || is_true "$AC"; then USB_BACK=$((USB_BACK+1)); else USB_BACK=0; fi
  if [ "$USB_BACK" -ge 2 ]; then INVALID=1; echo "AVISO: cable reconectado durante la medida (t=$((E-T0))s); corto"; break; fi
  sleep 5
done
echo "muestras=$N duracion_s=$(( $(date +%s)-T0 )) invalid=$INVALID"

python3 - "$CSV" "$RES" <<'PY'
import csv,sys,statistics
rows=list(csv.DictReader(open(sys.argv[1])))
out=['Android CPH2449 / AlphaDROID 16 BP4A.251205.006 — medida v4 (current_now, unidad mA validada con carga)']
R=[]
for r in rows:
    try:
        if r['status']=='3' and r['usb'].lower() in ('0','false') and r['ac'].lower() in ('0','false') and r['current_now'].lstrip('-').isdigit():
            R.append(int(r['current_now']))
    except Exception: pass
if R:
    out.append(f'pantalla encendida (Awake): n={len(R)} min={min(R)} max={max(R)} mean={statistics.mean(R):.2f} median={statistics.median(R):.1f} mA (current_now, status=3)')
    # duracion desde la primera a la ultima muestra valida
    eps=[int(r['epoch']) for r in rows if r['status']=='3' and r['usb'].lower() in ('0','false') and r['current_now'].lstrip('-').isdigit()]
    if len(eps)>1: out.append(f'duracion_muestreo_s={eps[-1]-eps[0]}')
else:
    out.append('sin muestras validas')
out.append('Condiciones: brillo 153/255 manual, animaciones 0, timeout 30 min, WiFi+adb TCP activos, sin tocar pantalla. SALAMI de referencia: 98,2 mA de reposo con pantalla encendida a brillo 1229/2047 (~60%), WiFi activa.')
open(sys.argv[2],'w').write('\n'.join(out)+'\n')
print('\n'.join(out))
PY

echo "esperando replug (hasta 20 min)..."
UP=0; REPLUG=0
for i in $(seq 1 600); do
  ROW=$(getw); U=$(p "$ROW" usb); AC=$(p "$ROW" ac)
  if is_true "$U" || is_true "$AC"; then UP=$((UP+1)); else UP=0; fi
  if [ "$UP" -ge 2 ]; then REPLUG=1; break; fi
  sleep 2
done
echo "replug=$REPLUG"
[ "$REPLUG" = 1 ] || { echo "TIMEOUT esperando replug; movil en Android y vigia parado"; exit 4; }
sleep 2
cd "$R/taller/dispositivos/proyecto-salami" || exit 5
. bin/salami-movil-lock.sh
salami_movil_lock_acquire "volver a mainline tras consumo Android v4" 5 || { echo LOCK_FAIL; exit 5; }
trap 'salami_movil_lock_release' EXIT INT TERM
timeout 18 adb -s "$W" reboot bootloader >/dev/null 2>&1 || echo "aviso: adb reboot bootloader rc=$?"
FBOK=0; for i in $(seq 1 60); do timeout 5 fastboot devices 2>/dev/null | grep -q fastboot && { FBOK=1; break; }; sleep 1; done
echo "fastboot=$FBOK"
if [ "$FBOK" = 1 ]; then timeout 12 fastboot --set-active=b >/dev/null 2>&1; echo "set_active_b_rc=$?"; timeout 12 fastboot reboot >/dev/null 2>&1 || true; fi
SSH="ssh -F /dev/null -i $HOME/.ssh/salami_ed25519 -p 2222 -o BatchMode=yes -o ConnectTimeout=2 root@${SALAMI_SSH_HOST:-192.0.2.2}"
OK=0; for i in $(seq 1 90); do if timeout 5 $SSH true 2>/dev/null; then OK=1; break; fi; sleep 2; done
echo "mainline_ssh=$OK"
if [ "$OK" = 1 ]; then
  H=0; for j in $(seq 1 40); do if timeout 6 $SSH 'dmesg 2>/dev/null | grep -q "rootfs-health: slot"' 2>/dev/null; then H=1; break; fi; sleep 2; done
  echo "health_en_dmesg=$H"
  timeout 45 $SSH 'echo boot_id=$(cat /proc/sys/kernel/random/boot_id); cat /var/lib/salami/rootfs.state; awk "\$2==\"/\" {print \$2,\$3,\$4}" /proc/mounts; /usr/local/bin/salami-ui-check 2>&1 | tail -2'
  systemctl --user start salami-vigia.service >/dev/null 2>&1 || true
  echo "vigia=$(systemctl --user is-active salami-vigia.service) guard=$(systemctl --user is-active salami-guard.service)"
fi
echo "======== $(date -Is) fin medida v4"
