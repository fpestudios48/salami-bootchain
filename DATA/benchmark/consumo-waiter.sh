#!/bin/sh
. /usr/local/bin/salami-env.sh
B=/sys/class/power_supply/qcom-battmgr-bat
U=/sys/class/power_supply/qcom-battmgr-usb
BL=/sys/class/backlight/ae94000.dsi.0
while [ "$(cat $U/online 2>/dev/null)" = "1" ]; do sleep 1; done
sleep 1
echo 1229 > $BL/brightness 2>/dev/null
swaymsg output DSI-1 dpms on >/dev/null 2>&1 || true
/usr/local/bin/salami-consumo fase reposo
sleep 300
echo 1229 > $BL/brightness 2>/dev/null
swaymsg output DSI-1 dpms on >/dev/null 2>&1 || true
/usr/local/bin/salami-consumo fase anim
/usr/local/bin/salami-panel-anim -t 300
/usr/local/bin/salami-consumo fase fin
echo "FIN $(date -u +%H:%M:%S) cap=$(cat $B/capacity)" >> /root/consumo-auto.log
