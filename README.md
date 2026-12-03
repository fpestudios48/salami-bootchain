# OnePlus 11 (salami) mainline bring-up: boot chain, Wi-Fi and audio

> **Closed as historical on 2026-12-03.** The work described here is finished and kept for
> reference. Current development moved to
> [salami-shell](https://github.com/fpestudios48/salami-shell) (UI) and
> [salami-camera-cphy](https://github.com/fpestudios48/salami-camera-cphy) (camera).
> No further changes are planned.

Measurements on a retail OnePlus 11 (CPH2449, salami, SM8550) booting mainline Linux 7.3-rc5 from a
USB/SSH environment. The work has three phases: the boot chain and payload layout (2026-11-01..07,
resumed on 11-29), the Wi-Fi WCN7850 over PCIe (11-30), and audio over SoundWire (11-30).

What it contains:
- the measured partition layout and boot flow, with the payload configurations that were tried;
- an experiment log (r01..r58) with evidence levels and a machine-readable CSV;
- the log channels that were tried and why they did not work;
- corrections to earlier conclusions that were later found to be confounded;
- Wi-Fi bring-up: PCIe power, MHI firmware load, MSI delivery, WPA2 association and data path;
- audio bring-up: ADSP split firmware, AudioReach topology, SoundWire clock-stop, PCM playback;
- minimal patches for the fixes that were needed, and the open questions that remain.

What it does not contain: proprietary firmware, keys, dumps or personal data.

Status: the kernel reaches user space with a live USB console; Wi-Fi scans, associates (WPA2, 5 GHz),
gets a DHCP lease and pings the internet; audio PCMs play through the DSP path (audible output with
wired headphones was not verified). Bluetooth and the speaker amplifiers remain open.

Evidence levels: measured (observed on the phone), inferred (follows from measurements) and unverified.

Files: `docs/`, `DATA/`, `patches/`. Licence: MIT for docs and data (see LICENSE and LICENSE-data); GPL-2.0 for the kernel patches (see NOTICE).
