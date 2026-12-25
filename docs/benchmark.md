# Boot and battery measurement: protocol and data (2026-12-15..18)

Reproducible protocol and raw CSVs for two measurements on one retail OnePlus 11 (salami, SM8550):
boot milestones of the SALAMI system and battery current in a few fixed states. All figures carry the
date, build and conditions below. This is not a comparison against Android: the Android series was
taken on another date, at another brightness and with a different runtime state.

## Files

| File | Content |
|---|---|
| `DATA/benchmark/salami-bench-arranque.sh` | Boot milestone reader (SSH; reads `/proc` and `dmesg`, writes a CSV). |
| `DATA/benchmark/salami-consumo.sh` | Battery sampling and per-phase summary. |
| `DATA/benchmark/salami-ssh-lib.sh` | SSH helpers used by the scripts (host key checked). |
| `DATA/benchmark/consumo-waiter.sh` | Waits until the USB cable is unplugged. |
| `DATA/benchmark/consumo-tasas-f65c9ab6.sh` | Refresh-rate sweep script (needs device helpers). |
| `DATA/benchmark/android-measure-v4.sh` | Android reference collector (not part of the SALAMI protocol). |
| `DATA/benchmark/consumo-final.csv` | SALAMI two-phase run: 178 samples. |
| `DATA/benchmark/consumo-tasas.csv` | SALAMI refresh-rate run. |
| `DATA/benchmark/consumo-v4.csv` | Android reference run: 112 samples. |
| `DATA/benchmark/RESULTADO-consumo-v4.txt` | Android reference summary. |

The scripts use `192.0.2.2` (TEST-NET-1) as the placeholder device address; set `SALAMI_SSH_HOST`
for a real device. The CSV files contain time, phase, voltage, current, capacity and brightness (or
Android battery fields).

## Boot milestones

Run on the device (root SSH over USB) and print a CSV with `boot_id,kernel,http_s,init2_s,dropbear_s,
salamid_s,sway_s,pipewire_s,waybar_s,ui_s`:

```sh
SALAMI_SSH_HOST=<ip> SALAMI_SSH_PORT=2222 SALAMI_SSH_KEY=~/.ssh/salami_ed25519 \
  bash DATA/benchmark/salami-bench-arranque.sh --csv
```

Measured 2026-12-17, kernel `7.3.0-rc5-salami-dirty`, build #297: rescue initramfs `http_s` 6.955 s,
`init2_s` 7.131 s, `dropbear_s` 10.370 s, `sway_s`/`pipewire_s` 15 s, `waybar_s`/`salami-ui-bin_s`
16 s. A later boot (build #298) gave 6.67 / 6.87 / 10.07 / 10 / 15 / 15 / 15 s. Android's
`sys.boot_completed=1` was observed at 16.52 s uptime, but it measures a different milestone: n=1
each, and no claim that one system is faster.

## Battery current

Requirements: cable unplugged, brightness fixed (the run used 1229/2047), `swayidle` stopped,
display on, session alive, modem offline, `wlan0` down, IRIS loaded but idle. There is no external
power meter: current comes from the battery gauge (`qcom-battmgr-bat`); `mW = V*I` is the mean
voltage times mean current, not absolute power outside the battery model.

```sh
sh DATA/benchmark/salami-consumo.sh start 30     # sample every 5 s
sh DATA/benchmark/salami-consumo.sh fase reposo  # 300 s quiet UI
salami-panel-anim -t 300 &                       # panel pattern
sh DATA/benchmark/salami-consumo.sh fase anim
sh DATA/benchmark/salami-consumo.sh fase fin
sh DATA/benchmark/salami-consumo.sh stop
sh DATA/benchmark/salami-consumo.sh leer /run/salami-consumo.csv
```

Measured 2026-12-15/16 on build #291, brightness 1229/2047, capacity 96-97 %, 5 min per phase
(`DATA/benchmark/consumo-final.csv`):

| Phase | n | Mean V (mV) | Mean I (mA) | min/max (mA) | Mean P (mW) |
|---|---|---|---|---|---|
| `reposo` (quiet UI) | 60 | 4350.9 | 98.2 ± 4.6 | 91 / 110 | 427.2 |
| `anim` (panel pattern) | 59 | 4331.9 | 158.3 ± 4.9 | 151 / 178 | 685.5 |

Animation minus quiet: +60.1 mA / +258.3 mW (~+60 %). The CSV `fin` phase has 56 samples because
7 reconnection samples at -142 mA are included; do not mix them with the 49 battery-only samples.

Refresh-rate sweep (2026-12-16, brightness 1229, cable unplugged; `DATA/benchmark/consumo-tasas.csv`):

| Rate | Quiet n / mA | Animation n / mA |
|---|---|---|
| 60 Hz | 23 / 164.1 | 24 / 198.5 |
| 90 Hz | 24 / 171.4 | 24 / 219.5 |
| 120 Hz | 24 / 182.6 | 24 / 236.3 |

120 vs 60 Hz: +18.5 mA quiet and +37.8 mA animated. The CSV keeps a 6-sample `transicion` and one
earlier `reposo` sample that are not part of the table. This sweep needs `salami-refresco` and
`salami-panel-anim` from the workshop, not included here.

## Android reference (not A/B)

Measured 2026-12-18 00:00:24-00:10:28 CET on Android 16 (CPH2449, build `BP4A.251205.006`, slot A),
display on, manual brightness 153/255, animations off, WiFi and adb TCP active, no charger:
112 samples every ~5 s, all `Awake`, `status=3`. After dropping the first 3 zero samples: n=109,
min 177, max 267, mean 223.24 mA, median 232.0 mA (`DATA/benchmark/consumo-v4.csv`). The unit
(mA, not uA) was checked with the charger (`current_now` 595 = `Max charging current` 595).
The SALAMI quiet reference (98.2 mA) is from another date, at brightness 1229/2047 (~60 %) and
`wlan0` down, so it is not a same-day or same-brightness comparison.

## Limits

- No external meter; one unit; single series per state; no n>=3.
- Not measured: WiFi, modem, camera or display-off consumption; `deep`; video/IRIS; absolute
  current with a reference meter.
- Boot and battery numbers belong to the builds named above; do not extrapolate to another image.
- Licence: AGPL-3.0-or-later for docs, data and scripts (see LICENSE, NOTICE); scripts are provided as measurement
  helpers, not as a supported installer.
