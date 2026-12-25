#!/bin/sh
# salami-consumo: telemetria de bateria para medir el consumo real del panel.
# Pensado para el movil con el CABLE QUITADO (con USB el cargador alimenta el sistema y
# la telemetria de la bateria no refleja la carga). Ver RE/A6C-PANEL-60HZ-MEDICION-2026-12-08.md.
#
# Uso:
#   salami-consumo start [minutos]   arranca el registro (por defecto 15 min) en segundo plano
#   salami-consumo fase reposo|anim|otro   marca la fase actual
#   salami-consumo stop              para el registro
#   salami-consumo leer [csv]        resumen por fase (mW, mA, deltas)
#
# CSV: hora,fase,voltaje_uv,corriente_ua,charge_counter_uah,capacidad,brillo
set -u
B=/sys/class/power_supply/qcom-battmgr-bat
BL=/sys/class/backlight/ae94000.dsi.0/brightness
OUT=${SALAMI_CONSUMO_CSV:-/run/salami-consumo.csv}
FASE_FILE=/run/salami-consumo.fase
PID_FILE=/run/salami-consumo.pid

muestrear() {
  : > "$OUT"
  echo 'hora,fase,voltaje_uv,corriente_ua,charge_counter_uah,capacidad,brillo' >> "$OUT"
  while :; do
    fase=$(cat "$FASE_FILE" 2>/dev/null || echo reposo)
    printf '%s,%s,%s,%s,%s,%s,%s\n' \
      "$(date -u +%H:%M:%S)" "$fase" \
      "$(cat $B/voltage_now 2>/dev/null)" \
      "$(cat $B/current_now 2>/dev/null)" \
      "$(cat $B/charge_counter 2>/dev/null)" \
      "$(cat $B/capacity 2>/dev/null)" \
      "$(cat $BL 2>/dev/null)" >> "$OUT"
    mkdir -p "${SALAMI_LOG_DIR:-/run/salami-log}" 2>/dev/null
    cp "$OUT" "${SALAMI_LOG_DIR:-/run/salami-log}/salami-consumo.csv" 2>/dev/null
    sleep 5
  done
}

case "${1:-}" in
  start)
    if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
      echo "ya hay un registro vivo (pid $(cat "$PID_FILE"))"; exit 1
    fi
    MIN=${2:-15}
    case "$MIN" in ''|*[!0-9]*) echo "ERROR: minutos no numericos: $MIN"; exit 2 ;; esac
    echo reposo > "$FASE_FILE"
    setsid sh "$0" _bucle "$MIN" >/dev/null 2>&1 < /dev/null &
    echo "$!" > "$PID_FILE"
    echo "registro iniciado (pid $!), $MIN min, csv $OUT"
    echo "recuerda: cable quitado y brillo fijo (sal /run/salami-consumo.fase)"
    ;;
  _bucle)
    MIN=${2:-15}; T=$((MIN * 60))
    case "$MIN" in ''|*[!0-9]*) rm -f "$PID_FILE"; exit 2 ;; esac
    muestrear & SAMP=$!
    sleep "$T"
    kill "$SAMP" 2>/dev/null
    rm -f "$PID_FILE"
    ;;
  fase)
    echo "${2:-reposo}" > "$FASE_FILE"; echo "fase=${2:-reposo}"
    ;;
  stop)
    # F51: matar el grupo del pidfile (setsid lo convierte en lider de grupo) en
    # vez de 'pkill -f salami-consumo', que casaba con este propio 'stop' y con
    # cualquier editor o ssh que citara la ruta.
    if [ -f "$PID_FILE" ]; then
      PID=$(cat "$PID_FILE" 2>/dev/null || true)
      case "$PID" in
        ''|*[!0-9]*) : ;;
        *) kill -TERM "-$PID" 2>/dev/null || kill -TERM "$PID" 2>/dev/null || true ;;
      esac
      rm -f "$PID_FILE"
    fi
    # Respaldo si falta el pidfile: patron anclado al subcomando _bucle, no el
    # texto 'salami-consumo' (que tambien casaba con 'stop' y con editores).
    pkill -f '^sh [^ ]*salami-consumo\.sh _bucle' 2>/dev/null || true
    echo 'parado'
    ;;
  leer)
    F=${2:-$OUT}
    [ -r "$F" ] || { echo "no puedo leer $F"; exit 1; }
    awk -F, 'NR>1 { n[$2]++; sv[$2]+=$3; si[$2]+=$4; si2[$2]+=$4*$4;
                       if (!($2 in mn) || $4<mn[$2]) mn[$2]=$4;
                       if (!($2 in mx) || $4>mx[$2]) mx[$2]=$4;
                       }
      END { printf "%-10s %5s %10s %10s %8s %8s %9s %9s\n", "fase", "n", "V_mV", "I_mA", "sd_mA", "min_mA", "max_mA", "mW";
            for (f in n) { v=sv[f]/n[f]/1000; i=si[f]/n[f]/1000;
                           m=si2[f]/n[f]; sd=(m-i*i*1000*1000); sd=(sd>0)?sqrt(sd)/1000:0;
                           printf "%-10s %5d %10.1f %10.1f %8.1f %8.1f %9.1f %9.1f\n", f, n[f], v, i, sd, mn[f]/1000, mx[f]/1000, (v/1000)*i }
            }' "$F"
    echo '(I > 0 = descargando; I < 0 = cargando en qcom-battmgr; mW = V*I medio)'
    ;;
  *)
    sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
    ;;
esac
