# Installed system on the OnePlus 11 (2026-11-29)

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
4. `/sbin/init2` mounts `/dev/pts` and `/home`, configures `usb0`, starts `udhcpd` and `telnetd`, and only then
   hands over to busybox init.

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
