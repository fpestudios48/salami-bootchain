# Installed system on the OnePlus 11 (2026-11-29)

> **Historical (2026-11-29).** This note describes the first single-slot installation with an
> `ext4` root on `boot_a`, before the current layout (btrfs root on `linux_root` with `@a`/`@b`/`@var`/
> `@etc`, read-only root, signed A/B OTA, `boot_b` with an embedded rescue/OTA initramfs, Wi-Fi and
> audio). It is kept for boot-chain history only. Do not use it to install. Follow the current
> third-party installation guide when it is published.

The phone boots a persistent Alpine Linux system from its own partition. Nothing is loaded from RAM at boot and
no computer is involved once the cable is plugged: power on, and the system comes up with a root shell over
the USB link.

## Partition layout

| Partition | Size | Role |
|---|---|---|
| boot_a | 192 MiB | kernel with the initramfs embedded (header v4, appended device tree, AVB footer NONE) |
| linux_root (sda14) | 64 GiB | ext4, the system root |
| linux_home (sda15) | 113 GiB | ext4, mounted at /home |

About 43 GB of the disk stay unallocated. The original `userdata` was removed to make room; the factory GPT
backup and the internal storage copy were taken beforehand.

## Boot chain

1. The bootloader starts `boot_a`. The kernel carries its initramfs, because the boot image ramdisk is ignored
   on this device (see `bootchain.md`).
2. The initramfs installs the USB gadget, then finds the partition with `PARTNAME=linux_root` in
   `/sys/class/block/*/uevent`, mounts it read-write and moves `/dev`, `/proc` and `/sys` into it.
3. `switch_root /newroot /bin/sh /sbin/init2`. Going through a shell first matters: if the final `exec` of
   the system init fails, PID 1 survives instead of panicking.
4. The initramfs runs `e2fsck -p` on the root partition before mounting it read-write, so an interrupted boot does
   not mount a dirty filesystem.
5. `/sbin/init2` mounts `/dev/pts` and `/home`, configures `usb0`, starts `udhcpd`, `telnetd` and `dropbear`
   (SSH, port 2222, key only), and only then hands over to busybox init.
6. The panel is an AMB670YF07 **FS**; the device tree must say `samsung,amb670yf07-fs`. The DCS ID read fails on
   this unit, so the driver falls back to the match-data variant and the wrong one initialises the panel with the
   wrong command sequence.

## Details worth keeping

- The busybox shipped by Alpine does **not** include the `udhcpd` or `telnetd` applets; both return status 127.
  A static busybox is copied into the system as `/usr/local/bin/busybox-net` and used only for those two.
- `telnetd` starts and reports success without `/dev/pts`, but every connection is refused. The mount is not
  optional.
- `/init2.log` on the root partition records each step and its return code. It is the first thing to read when
  the system boots but does not answer.
- The UFS LUN enumeration is not stable across reboots: the same partition appears as `sda14` in one boot and
  `sdb14` in the next. Partitions are found by `PARTNAME` in `/sys/class/block/*/uevent`, never by device name.
- The framebuffer console is blanked after ten minutes by default (`consoleblank`), and `fb0/blank` came back
  at 4 even with `consoleblank=0` on the command line. `init2` writes 0 to it at boot.

## Access

The host receives `a private address` by DHCP from the phone and a root shell is available at
`telnet the phone USB address 2323`. Holding volume up and power at boot still reaches fastboot, and the installer
image described in `log-channels.md` can be booted from there without touching any partition.

## Status

Working: serial console over USB, root filesystem, home, UFS access, DRM with the panel initialised, touch,
CPU frequency scaling, GPU firmware and devfreq, battery and charger telemetry through the ADSP, and an ALSA
card with playback and capture PCMs.

Missing: Wi-Fi (PCIe does not initialise and ath12k is not built in), audio output through the speakers (the
`tfa98xx` amplifiers have no mainline driver), modem, camera, and a watchdog that survives a hard hang.

## Channels into the system

Three independent ways in, in order of preference:

1. SSH over the USB network (`dropbear`, port 2222, key only). The phone hands a private address to the host by
   DHCP and answers on the phone USB address.
2. A CDC-ACM serial function in the same USB gadget: the host sees `/dev/ttyACM0` and the phone runs a getty on
   `/dev/ttyGS0`. This survives a broken network stack, which is why it exists.
3. Telnet on 2323, kept as a last resort until SSH has proven itself for a while.

## When the boot fails

The initramfs sets up the USB gadget before it looks at the disk, so a failed boot still leaves a channel. Before
handing over with `switch_root` it checks that the root filesystem mounted and that `/bin/sh` and `/sbin/init2`
are executable; if any of them is missing it stays in RAM, starts DHCP and the CGI shell on port 8080 instead of
panicking. This is not theoretical: removing `init2` on purpose used to produce a panic loop, and that is how the
check was added.

`/init2.log` on the root partition records each step of the boot with its return code, and `syslogd` keeps
the kernel messages of the current boot in `messages` under `/home` on the device.
