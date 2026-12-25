#!/bin/sh
# consumo-tasas-f65c9ab6.sh — ventana de consumo por tasa FHD 60/90/120 (OnePlus 11 salami).
# Se ejecuta EN el movil: espera a que se quite el cable USB y encadena
# reposo + animacion a 60, 90 y 120 Hz con brillo fijo y sin swayidle.
# Al terminar (o si vuelve el cable) restaura brillo, tasa guardada y swayidle.
set -u
. /usr/local/bin/salami-env.sh
B=/sys/class/power_supply/qcom-battmgr-bat
U=/sys/class/power_supply/qcom-battmgr-usb
BL=/sys/class/backlight/ae94000.dsi.0/brightness
LOG_DIR=${SALAMI_LOG_DIR:-/run/salami-log}
LOG=$LOG_DIR/consumo-tasas-f65c9ab6.log
ANIM=/usr/local/bin/salami-panel-anim
CONS=/usr/local/bin/salami-consumo
REF=/usr/local/bin/salami-refresco
CSV=$LOG_DIR/salami-consumo-f65c9ab6.csv
AG=f65c9ab6
RATE_SAVED=$(cat /root/.config/salami/refresco 2>/dev/null | tr -dc '0-9')
[ -n "$RATE_SAVED" ] || RATE_SAVED=120
BR_SAVED=$(cat "$BL" 2>/dev/null | tr -dc '0-9')
[ -n "$BR_SAVED" ] || BR_SAVED=1229

log() { printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >> "$LOG"; }

restaurar() {
  echo "$BR_SAVED" > "$BL" 2>/dev/null
  "$REF" aplicar "$RATE_SAVED" >/dev/null 2>&1 || true
  setsid sh /root/swayidle-start.sh >/dev/null 2>&1 < /dev/null &
  log "restaurado br=$BR_SAVED tasa=$RATE_SAVED"
}

abortar() {
  log "ABORT $*"
  "$CONS" stop >/dev/null 2>&1 || true
  cp /run/salami-consumo.csv "$CSV" 2>/dev/null || true
  restaurar
  exit 3
}

esperar() { # espera n s; aborta si vuelve el cable
  n=$1
  while [ "$n" -gt 0 ]; do
    [ "$(cat "$U/online" 2>/dev/null)" = "0" ] || abortar "cable reconectado online=$(cat "$U/online" 2>/dev/null)"
    sleep 5
    n=$((n - 5))
  done
}

# Preparar: parar swayidle (para que no atenue ni apague) y esperar el desenchufe.
for p in $(pidof swayidle 2>/dev/null); do kill "$p" 2>/dev/null; done
log "esperando desenchufe usb_online=$(cat "$U/online" 2>/dev/null) cap=$(cat "$B/capacity" 2>/dev/null) br=$BR_SAVED rate_guardada=$RATE_SAVED agent=$AG"
while [ "$(cat "$U/online" 2>/dev/null)" != "0" ]; do sleep 1; done
sleep 3
log "desenchufado cap=$(cat "$B/capacity" 2>/dev/null)"
echo 1229 > "$BL" 2>/dev/null
swaymsg output DSI-1 dpms on >/dev/null 2>&1 || true
"$CONS" start 30 >/dev/null 2>&1 || true

for hz in 60 90 120; do
  "$REF" aplicar "$hz" >> "$LOG" 2>&1
  "$CONS" fase transicion
  sleep 10
  log "fase=reposo-$hz usb=$(cat "$U/online" 2>/dev/null) cap=$(cat "$B/capacity" 2>/dev/null) estado=$("$REF" estado 2>/dev/null)"
  "$CONS" fase "reposo-$hz"
  esperar 120
  log "fase=anim-$hz estado=$("$REF" estado 2>/dev/null)"
  "$CONS" fase "anim-$hz"
  "$ANIM" -t 120 > "$LOG_DIR/consumo-tasas-$AG-anim-$hz.log" 2>&1
  log "anim-$hz fin $(tail -1 "$LOG_DIR/consumo-tasas-$AG-anim-$hz.log" 2>/dev/null)"
done

"$CONS" fase fin
log "fases hechas cap=$(cat "$B/capacity" 2>/dev/null)"
cp /run/salami-consumo.csv "$CSV" 2>/dev/null || true
"$CONS" stop >/dev/null 2>&1 || true
restaurar
log "FIN"
