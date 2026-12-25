# Audio bring-up on the OnePlus 11 (2026-11-30)

Goal: get the SM8550 audio stack to a PCM that actually runs: ADSP firmware, the AudioReach topology,
the SoundWire links and the WCD938x codec. This note records what was needed, what was measured and what
is still open.

## 1. ADSP firmware

The kernel image used for the earlier boot work carried no ADSP firmware, so `remoteproc1` (adsp) stayed
`offline` and no audio component could probe. The OTA `modem.img` (a FAT image) contains the ADSP in the
split PIL layout, not as a single `adsp.mbn`:

| file | size | note |
|---|---|---|
| `adsp.mdt` | 8.5 KiB | header/metadata |
| `adsp.b00..adsp.b56` | 35 MB total | 56 of 59 segment indices; 31, 36 and 57 are hash segments |
| `adsp_dtb.mdt` + `adsp_dtb.b00..02` | 12 KiB | device tree segments |

7.3-rc5 boots an ADSP with `firmware-name = "...adsp.mdt", "...adsp_dtb.mdt"`; naming a single `.mbn`
does not work for this split layout. All files were embedded with `CONFIG_EXTRA_FIRMWARE` (the kernel
requests `adsp.bNN` up to the last segment, so every shipped segment must be present).

Result: `remoteproc1: Booting fw image .../adsp.mdt`, then `remote processor adsp is now up`.

## 2. AudioReach topology

`q6apm` loads a topology whose name is built from the card: `qcom/<driver_name>/<card_name>-tplg.bin`.
With the `snd-sc8280xp` machine driver (`driver_name` `sm8550`) and `model = "SM8550-QRD"`, the file is
`qcom/sm8550/SM8550-QRD-tplg.bin`. It is in the linux-firmware tree (`qcom/sm8550/`); the `SM8550-HDK`
file there is byte-identical, so only the card name changes. Loading it creates the card with its PCMs.

## 3. SoundWire

The RX link carries the WCD938x. Without a change, the controller treats the dialog as a slave that can
clock-stop even when a slave has no driver bound; the prepare/deprepare handshake then times out with
`sdw-master-2-0: clock stop deprepare wait failed: -110` on PCM close. The patch in `patches/0003` keeps
the bus clock running when any slave on the link is driverless or requires Clock-Stop Mode 1, so runtime
resume re-initialises the controller instead of using a clock-stop sequence.

With the patch, five consecutive PCM open/close cycles plus the runs below produced no `-110`. One
isolated `wcd9380-codec ... Parity error detected` appeared when the codec route was powered up and did
not recur in any playback run; it is recorded as an observation, not as a blocker.

## 4. What was measured

- `cat /proc/asound/cards` -> card 0 `SM8550-QRD` (machine `sm8550`), PCMs MultiMedia1/2/3/4/6.
- `wcd938x_codec` bound to `sdw:2:0:0217:010d:00:4` and `sdw:3:0:...:00:3`; headset jack input
  registered.
- `aplay` of a 2 s, 48 kHz, 16-bit stereo WAV: `rc=0`, with the FE `MultiMedia1 Playback` and the BE
  `WCD Playback` opened, `hw_params`, trigger start/stop, `hw_free` and close all completing.
- The FE/BE DPCM path only connects after the route is applied: the ALSA switch
  `RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1` must be on, plus the WCD938x headphone switches and the
  RX macro muxes (the sequence published in the upstream SM8550-HDK UCM profile).
- The switch is a two-value boolean; user-space tools only wrote the first value. The first value is
  enough for the DPCM mapping, so playback works, but the second value could not be set.
- `salami-tone`, a small raw-ALSA test program, reports `DRAIN` EIO on close; `aplay` closes cleanly, so
  this is a property of that test program rather than of the card.

## 5. What remains open

- Audible output was not verified: the configured path is the WCD938x headphone output and no wired
  headphones were available during the session.
- The speaker amplifiers on this board are TFA98xx; there is no mainline driver in this tree, so the
  speaker path is out of scope for now.
- Bluetooth audio is a separate stack: the controller firmware (`qca/hmtbtfw20.tlv`) was missing and no
  profile was brought up.
- Suspend/resume and long-run stability of the audio path were not tested.

## 6. Reproduction sketch

1. Build 7.3-rc5 with the salami device tree, the ADSP split firmware embedded under
   `qcom/sm8550/oneplus/salami/` and the `SM8550-QRD-tplg.bin` file under `qcom/sm8550/`.
2. Apply `patches/0003` (SoundWire clock-stop) and `patches/0004` (ADSP `.mdt` names).
3. Boot slot B; check `remoteproc1` is running and `card0` exists.
4. Apply the headphone route with the mixer controls listed in section 4, then play a 48 kHz stereo WAV
   through `hw:0,0`.
