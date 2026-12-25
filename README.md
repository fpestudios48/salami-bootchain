# OnePlus 11 (salami) mainline bring-up: boot chain, Wi-Fi and audio

> **Historical since 2026-12-03**, kept for reference. Current work continues in the project
> workshop and the [salami-shell](https://github.com/fpestudios48/salami-shell) (UI) and
> [salami-camera-cphy](https://github.com/fpestudios48/salami-camera-cphy) (camera) repos.
> Follow-ups added later: modem/CDSP on 2026-12-09 (below) and the boot/battery benchmark on 2026-12-22.

Measurements on a retail OnePlus 11 (CPH2449, salami, SM8550) booting mainline Linux 7.3-rc5 from
USB/SSH: boot chain and payload layout (2026-11-01..07, resumed 11-29), Wi-Fi WCN7850 over PCIe and audio over SoundWire (both 11-30).

What it contains: the measured partition layout and boot flow; an experiment log (r01..r58) with
evidence levels and a CSV (r01-r48); a boot and battery benchmark ([docs/benchmark.md](docs/benchmark.md)); the
log channels tried; corrections to confounded conclusions; Wi-Fi bring-up; audio bring-up; minimal patches; and the open questions.

## 2026-12-09 follow-up: modem and CDSP

The modem firmware is **not** built into the kernel image. The `request_firmware -2` at 0.28 s is
from the **CDSP** (`remoteproc2`), requested before root is mounted; the modem only reports
available. Adding the CDSP segments to `CONFIG_EXTRA_FIRMWARE` removes the error and CDSP boots at
0.35 s. The modem does not start by itself: userspace starts rmtfs and then the modem, which
announces QRTR node 0 but does not stay up (an `rf_nr5g_instance.c` assertion restarts it about
every 11 s), and no QMI service (id 0x0) appears, so no modem manager or QMI tool can attach.
Details, logs and levels: [`docs/modem-remoteproc.md`](docs/modem-remoteproc.md).

Status at 2026-11-30: the kernel reaches user space over the USB console; Wi-Fi scans, associates (WPA2,
5 GHz), gets a DHCP lease and pings; audio PCMs play through the DSP path (wired-headphone
output not verified); Bluetooth and the speaker amplifiers remain open. Evidence levels:
measured, inferred, unverified. No proprietary firmware, keys, dumps or personal data.

Files: `docs/`, `DATA/`, `patches/`. Licence: AGPL-3.0-or-later for docs, scripts and data (LICENSE); GPL-2.0-only for the patches and kernel excerpts (NOTICE, LICENSE-GPL-2.0).
