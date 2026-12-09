# RK3566 KVM boards

**[Reserve the WarpKVM 01](https://warpkvm.com/store/warpkvm-01?utm_source=github&utm_medium=readme&utm_campaign=rk3566-kvm-boards)** ·
**[Join our Discord](https://discord.gg/7eus4CZ4DT)** ·
**[warpkvm.com](https://warpkvm.com/?utm_source=github&utm_medium=readme&utm_campaign=rk3566-kvm-boards)**

An open hardware IP KVM: a Rockchip RK3566 main board with an RK628H HDMI
receiver, a two-port gigabit switch, WiFi 6 and Bluetooth, plus a USB and power
board with USB-C power in, USB-C device and host ports, and PoE. It captures
1080p60 HDMI over a 4-lane MIPI CSI-2 link. We built it while developing
[WarpKVM](https://warpkvm.com/?utm_source=github&utm_medium=readme&utm_campaign=rk3566-kvm-boards) and are releasing it as open hardware so
anyone can build on it.

> **Not the board in our product.** This design is where WarpKVM started. We
> moved on from it because we wanted something faster and more capable, with
> 4K60 capture, and that became the
> [WarpKVM 01](https://warpkvm.com/01?utm_source=github&utm_medium=readme&utm_campaign=rk3566-kvm-boards): a 4K60 KVM over IP,
> remote control that feels local.

| Main board RevB | USB and power board RevA.2 |
|---|---|
| ![Main board RevB, top](main-board/images/revb-top.png) | ![USB and power board RevA.2, top](power-board/images/reva2-top.png) |
| ![Main board RevB, bottom](main-board/images/revb-bottom.png) | ![USB and power board RevA.2, bottom](power-board/images/reva2-bottom.png) |

![RevA on the bench: the main board on top, the USB and power board underneath](main-board/images/reva-photo.webp)

*RevA on the bench, with the USB and power board underneath.*

| | |
|---|---|
| SoC | Rockchip RK3566 (4x Cortex-A55, Mali-G52, H.264/H.265 encode and decode) |
| Memory | 1 GB DDR3 (2 x 16-bit) |
| Storage | SPI NOR for the bootloader, microSD for the system |
| HDMI in | RK628H to MIPI CSI-2, 4 lanes, 1080p60, with HDMI audio |
| HDMI out | From the SoC, up to 4K60 |
| Ethernet | RTL8363NB switch: two gigabit RJ45 ports |
| Wireless | AIC8800D40 module (BL-M8800DS2-40): WiFi 6 and Bluetooth 5.4, U.FL antenna connector |
| USB | On the power board: a USB-C device port (keyboard and mouse emulation) and a USB-C host port |
| Power | 5 V over USB-C, or PoE through the power board's MP8007 converter, with a TPS2121 switching between them |
| Boards | Main: 83 x 49.7 mm, 8 layers. Power: 2 layers. Joined by a 10-pin FPC and two 4-pin headers |

## What you need

Besides the two assembled boards:

| Part | Notes |
|---|---|
| 10-pin FFC cable, 0.5 mm pitch | Joins the main board's J6 to the power board's J3 (both HC-FPC-05-09-10RLTAG). Carries both USB ports and the maskrom line. |
| 2.4/5 GHz WiFi antenna with a U.FL (IPEX MHF I) plug | For J1 on the main board. WiFi is the network on RevA. |
| microSD card, 8 GB or larger | The image is 2.5 GB. |
| USB-C power supply, 5 V 3 A | Into the power board's power input, unless you power it over PoE. |
| USB to serial adapter at 3.3 V (optional) | For the debug header J5 at 1500000 baud. It must handle 1.5 Mbaud: FT232R, CH343, CP2102N and CH340 do; a classic CP2102 does not. |

## Status

| Revision | State |
|---|---|
| Main board RevA | Built and brought up. Passed on the bench: HDMI capture at 1080p60 (300 frames, clean), HDMI input audio, HDMI output with audio, USB keyboard and mouse emulation, USB host, WiFi, Bluetooth, the GPU, and booting from SPI NOR and microSD. Wired Ethernet does not work (the RGMII lines are not crossed) and only 512 MB of the RAM is usable. Rechecked on 2026-12-08 with this repository's Debian image ([docs/TESTING.md](docs/TESTING.md)). |
| **Main board RevB** (this design) | Fixes the RevA faults. **Not yet built**: every RevB change is fixed in the design but not validated on hardware. |
| Power board RevA | Built and used with main board RevA: USB-C power in, USB device and host ports. PoE power did not work. |
| **Power board RevA.2** (this design) | Makes PoE the preferred input of the power switch so PoE works. **Not yet built.** |

What changed is in [docs/REVB-CHANGES.md](docs/REVB-CHANGES.md), and everything
found on RevA, fixed or not, is in [docs/KNOWN-ISSUES.md](docs/KNOWN-ISSUES.md).

## What is here

Each board has the same layout, like our
[RK628 bridge boards](https://github.com/WarpKVM/rk628-bridge-boards):

| Path | What |
|---|---|
| `main-board/`, `power-board/` | One folder per board |
| `.../schematic/` | The schematic as a PDF |
| `.../cad/` | The Fusion archive (`.f3z`), plus EAGLE `.sch` and `.brd` files that KiCad can import |
| `.../fab/` | Gerbers and drill file, JLCPCB BOM and pick-and-place with the not-fitted lists, and fab notes |
| `.../images/` | Renders and photos |
| `bsp/dts/` | Device trees: `rk3566-kvm-board-reva.dts` (tested), `rk3566-kvm-board-revb.dts` (untested) and the RK628H capture path |
| `bsp/patches/` | Kernel, U-Boot and WiFi driver patches |
| `bsp/configs/` | The kernel and U-Boot configs of the tested RevA image |
| `bsp/rootfs/` | Board files installed in the image: USB HID gadget, capture helper, switch and Bluetooth services |
| `docs/TESTING.md` | A checkout for a freshly built board |
| `image/build.sh` | Builds a Debian 12 SD card image from pinned sources ([`bsp/BASES.txt`](bsp/BASES.txt)) |

## Building the image

For main board RevB you can skip the build: a ready image is on the
[Releases page](https://github.com/WarpKVM/rk3566-kvm-boards/releases/latest)
(`rk3566-kvm-revb.img.xz`, with checksums). It is untested on RevB, since no
RevB has been built yet, but it is the same software that passed checkout on
RevA, with the RevB device tree. Flash it with balenaEtcher or Raspberry Pi
Imager, then follow the first boot steps below. For RevA, build it with
`./image/build.sh reva`.

To build it yourself, on an x86_64 Debian 12 or Ubuntu 22.04+ machine, with the host packages listed
at the top of the script (no root needed to build):

```bash
./image/build.sh reva      # or revb
sudo dd if=out/rk3566-kvm-reva.img of=/dev/sdX bs=4M conv=fsync status=progress
```

The script fetches Rockchip's develop-6.1 kernel, U-Boot v2024.10, the Radxa
AIC8800 driver and Rockchip's DDR and BL31 blobs at the commits in
`bsp/BASES.txt`, applies the patches, and unpacks a Debian bookworm root
filesystem.

The serial console is on the 3-pin header J5, at 1500000 baud. The first boot finishes the Debian install on the board (several minutes)
and reboots once. Then log in as `root` with the password `rk3566`, which you
must change at the first login. Join
WiFi from the console with `wpa_passphrase` (see
`/etc/wpa_supplicant/wpa_supplicant.conf`), then `ifup wlan0`.

The image carries U-Boot for the microSD card. The tested RevA boards run U-Boot
from the SPI NOR, which the boot ROM tries first; to put it there, write
`out/u-boot-rockchip-spi.bin` from Linux with
`flashcp u-boot-rockchip-spi.bin /dev/mtd0`.

## Using it

- **HDMI capture:** `rk628-capture info` shows what the source is sending,
  `rk628-capture frames` captures 300 frames and reports the rate,
  `rk628-capture audio` records HDMI audio, and `rk628-capture stream` serves
  a 720p MJPEG preview (software encoded, for checking the picture, not for
  remote control).
- **Keyboard and mouse:** `hid-gadget.sh up` turns the USB-C port into a USB
  keyboard (`/dev/hidg0`) and mouse (`/dev/hidg1`); `hid-gadget.sh test` types
  a word and moves the mouse on the connected computer.
- **HDMI out, LEDs and buttons** are in the device tree: the LEDs are under
  `/sys/class/leds`, and the BT pairing and recovery buttons are input keys.

The hardware video encoder is in the kernel (Rockchip MPP). Using it for a
low-latency stream is up to you: this repository stops at the board.

## Disclaimer

These boards and their software are provided as is, with no warranty of any
kind. They are reference designs we've tested as described above, not certified
products, and RevB has not been built. Building, modifying or using them is at
your own risk: check the design against your own requirements, and we're not
liable for damage to your hardware, your source devices or anything else. The
full terms are in the license files (CERN-OHL-S-2.0 for hardware, GPL-2.0 for
software).

## Licenses

- Hardware (schematics, layout, gerbers): CERN-OHL-S-2.0, see `LICENSE-HARDWARE`
- Software (device trees, patches, configs, scripts): GPL-2.0, see
  `LICENSE-SOFTWARE`. The device trees are dual licensed GPL-2.0+ or MIT, as
  their headers say.

Build, change and sell these boards under those licenses. WarpKVM is our
trademark, so please don't sell copies under that name, and remove the WarpKVM
name and logo from the silkscreen before you sell them; "based on the WarpKVM
RK3566 board" is fine.

## Related

- [RK628H HDMI to MIPI CSI-2 bridge boards](https://github.com/WarpKVM/rk628-bridge-boards):
  the same capture chip on small bridge boards for other hosts.
- [Discord](https://discord.gg/7eus4CZ4DT): questions, builds and ports.

## About WarpKVM

This board is where the WarpKVM hardware started. The
[WarpKVM 01](https://warpkvm.com/01?utm_source=github&utm_medium=readme&utm_campaign=rk3566-kvm-boards)
is the product: a low-latency IP KVM for remote control that feels local.
[Reserve one](https://warpkvm.com/store/warpkvm-01?utm_source=github&utm_medium=readme&utm_campaign=rk3566-kvm-boards) or come say hi on
[Discord](https://discord.gg/7eus4CZ4DT).
