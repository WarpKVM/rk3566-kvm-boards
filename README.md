# RK3566 KVM boards

**[Reserve the WarpKVM 01](https://warpkvm.com/store/warpkvm-01?utm_source=github&utm_medium=readme&utm_campaign=rk3566-kvm-boards)** ·
**[Join our Discord](https://discord.gg/7eus4CZ4DT)** ·
**[warpkvm.com](https://warpkvm.com/?utm_source=github&utm_medium=readme&utm_campaign=rk3566-kvm-boards)**

This is the first IP KVM we designed. It's a Rockchip RK3566 main board with an
RK628H HDMI capture chip, a two-port gigabit switch and WiFi 6, stacked on a
small USB and power board with USB-C and PoE. It captures 1080p60 HDMI and
shows up on the target computer as a USB keyboard and mouse. We're open
sourcing all of it (schematics, layout, gerbers, BOMs and a Debian image) so
you can build your own or use it as a starting point.

> **Heads up: this isn't the hardware inside the WarpKVM 01.** We outgrew it.
> We wanted more speed and 4K60 capture, so we built a new platform, and that
> became the [WarpKVM 01](https://warpkvm.com/01?utm_source=github&utm_medium=readme&utm_campaign=rk3566-kvm-boards), our 4K60 KVM over IP.

| Main board RevB | USB and power board RevA.2 |
|---|---|
| ![Main board RevB, top](main-board/images/revb-top.png) | ![USB and power board RevA.2, top](power-board/images/reva2-top.png) |
| ![Main board RevB, bottom](main-board/images/revb-bottom.png) | ![USB and power board RevA.2, bottom](power-board/images/reva2-bottom.png) |

![RevA on the bench, main board on top of the USB and power board](main-board/images/reva-photo.webp)

*Our RevA on the bench, with the USB and power board underneath.*

## Specs

| | |
|---|---|
| SoC | Rockchip RK3566 (4x Cortex-A55, Mali-G52, H.264/H.265 encode and decode) |
| Memory | 1 GB DDR3L (two 512 MB Micron MT41K256M16 chips) |
| Storage | SPI NOR for the bootloader, microSD for the OS |
| HDMI in | RK628H to MIPI CSI-2 (4 lanes), 1080p60, with audio |
| HDMI out | Up to 4K60, from the SoC |
| Ethernet | Two gigabit RJ45 ports through an RTL8363NB switch |
| Wireless | WiFi 6 and Bluetooth 5.4 (AIC8800D40 module), U.FL antenna connector |
| USB | USB-C device port for keyboard and mouse, USB-C host port (both on the power board) |
| Power | 5 V USB-C or PoE, with a TPS2121 switching between them |
| Size | 83 x 49.7 mm. The main board is 8 layers, the power board 2 |

## What else you need

| Part | Notes |
|---|---|
| 10-pin FFC cable, 0.5 mm pitch | Connects J6 on the main board to J3 on the power board. It carries both USB ports and the maskrom line. |
| 2.4/5 GHz WiFi antenna with a U.FL (IPEX MHF I) plug | Goes on J1 on the main board. |
| microSD card, 8 GB or bigger | The image is 2.5 GB. |
| USB-C power supply, 5 V 3 A | Not needed if you power it over PoE. |
| 3.3 V USB to serial adapter (optional) | For the debug header J5. It runs at 1500000 baud, which FT232R, CH343, CP2102N and CH340 adapters handle and an older CP2102 can't. |

## Status

| Board | Where it's at |
|---|---|
| Main board RevA | Built and tested. HDMI capture at 1080p60, HDMI audio in and out, USB keyboard and mouse, USB host, WiFi, Bluetooth and the GPU all work. Wired Ethernet doesn't (the RGMII lines weren't crossed) and only 512 MB of the RAM shows up. We retested it on 2026-12-08 with the image from this repo ([docs/TESTING.md](docs/TESTING.md)). |
| **Main board RevB** (this design) | Fixes the RevA problems. Not built yet, so none of the fixes have been proven on hardware. |
| Power board RevA | Built and used with main board RevA. PoE didn't work. |
| **Power board RevA.2** (this design) | Fixes PoE by making it the preferred input. Not built yet. |

The RevB changes are written up in [docs/REVB-CHANGES.md](docs/REVB-CHANGES.md),
and everything we found on RevA is in [docs/KNOWN-ISSUES.md](docs/KNOWN-ISSUES.md).

## What's in the repo

Each board folder is laid out the same way as our
[RK628 bridge boards](https://github.com/WarpKVM/rk628-bridge-boards).

| Path | What's there |
|---|---|
| `main-board/`, `power-board/` | One folder per board |
| `.../schematic/` | Schematic PDF |
| `.../cad/` | Fusion archive (`.f3z`), plus EAGLE `.sch` and `.brd` files you can import into KiCad |
| `.../fab/` | Gerbers, drill file, JLCPCB BOM and pick-and-place, and fab notes |
| `.../images/` | Renders and photos |
| `bsp/` | Device trees, kernel and U-Boot patches and configs, and the board files that go into the image |
| `image/build.sh` | Builds the Debian SD card image |
| `docs/` | RevB changes, known issues and our test checklist |

## Software

### Use the prebuilt image

The easiest way to get going is the RevB image on the
[Releases page](https://github.com/WarpKVM/rk3566-kvm-boards/releases/latest).
Flash `rk3566-kvm-revb.img.xz` with balenaEtcher or Raspberry Pi Imager. It's
the same software we tested on RevA with the RevB device tree swapped in, but
nobody has built a RevB yet, so treat it as untested.

### First boot

Hook a serial adapter to J5 and power up. The first boot finishes installing
Debian on the board, which takes about 10 minutes, then it reboots by itself.
Log in as `root` with the password `rk3566` (it'll make you pick a new one).

On RevB, plug in Ethernet and the board should get an address over DHCP. For
WiFi, run this on the console and then SSH in:

```bash
wpa_passphrase 'YourSSID' 'YourPassphrase' >> /etc/wpa_supplicant/wpa_supplicant.conf
ifdown wlan0; ifup wlan0
```

### Build it yourself

On an x86_64 machine running Debian 12 or Ubuntu 22.04 or newer (no root
needed):

```bash
./image/build.sh revb      # or reva
sudo dd if=out/rk3566-kvm-revb.img of=/dev/sdX bs=4M conv=fsync status=progress
```

The script pulls Rockchip's develop-6.1 kernel, U-Boot v2024.10, the AIC8800
WiFi driver and Rockchip's DDR and BL31 blobs at the commits pinned in
[`bsp/BASES.txt`](bsp/BASES.txt), applies our patches and builds a Debian
bookworm image. The host packages it needs are listed at the top of the script.

The image boots U-Boot from the microSD card. Our RevA boards run U-Boot from
the SPI NOR instead, which the boot ROM checks first. To put it there, run
`flashcp u-boot-rockchip-spi.bin /dev/mtd0` on the board.

## Using it

- `rk628-capture info` tells you what the HDMI source is sending.
  `rk628-capture frames` grabs 300 frames and reports the frame rate,
  `rk628-capture audio` records the HDMI audio, and `rk628-capture stream`
  serves a 720p MJPEG preview so you can see the picture. The preview is
  software encoded, so it's for checking things, not for remote control.
- `hid-gadget.sh up` turns the USB-C device port into a keyboard and mouse, and
  `hid-gadget.sh test` types a word and wiggles the mouse on the connected
  computer.
- The LEDs are under `/sys/class/leds`, and the BT pairing and recovery buttons
  show up as input keys.

The RK3566 has a hardware H.264/H.265 encoder (Rockchip MPP), but turning this
into a low-latency remote stream is up to you. This repo covers the hardware and
a base OS.

## Disclaimer

These boards and their software are provided as is, with no warranty of any
kind. They're reference designs we've tested as described above, not certified
products, and RevB hasn't been built yet. Building, modifying or using them is
at your own risk. Check the design against your own requirements. We're not
liable for damage to your hardware, your source devices or anything else. The
full terms are in the license files (CERN-OHL-S-2.0 for hardware, GPL-2.0 for
software).

## Licenses

- Hardware (schematics, layout, gerbers): CERN-OHL-S-2.0, see `LICENSE-HARDWARE`
- Software (device trees, patches, configs, scripts): GPL-2.0, see
  `LICENSE-SOFTWARE`. The device trees are dual licensed GPL-2.0+ or MIT, as
  their headers say.

You're free to build, modify and sell these boards under those licenses.
WarpKVM is our trademark, though, so please don't sell them under the WarpKVM
name, and take our name and logo off the silkscreen first. Calling them "based
on the WarpKVM RK3566 board" is fine.

## Say hi

Questions, builds and ports are all welcome on our [Discord](https://discord.gg/7eus4CZ4DT). If you only
want the capture chip, check out our
[RK628H bridge boards](https://github.com/WarpKVM/rk628-bridge-boards). And if
you'd rather have a KVM that just works, take a look at the
[WarpKVM 01](https://warpkvm.com/01?utm_source=github&utm_medium=readme&utm_campaign=rk3566-kvm-boards) and [reserve one](https://warpkvm.com/store/warpkvm-01?utm_source=github&utm_medium=readme&utm_campaign=rk3566-kvm-boards).
