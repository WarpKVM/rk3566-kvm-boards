# Testing a board

A checkout for a freshly built board, in the order that finds faults fastest.
Run it from the serial console (J5, 1500000 baud) until WiFi is up, then over
SSH. Every command is in the image.

For RevA, a pass on each step matches what RevA did on the bench. For RevB,
steps 2 and 7 also check the RevB fixes.

## 0. First boot

- The first boot finishes the Debian install and reboots once. The console
  prints `firstboot: done, rebooting`.
- Log in as `root` / `rk3566` and set a new password.
- `cat /etc/kvm-board-rev` shows the revision the image was built for.
- `dmesg | grep -iE 'error|fail' | head` shows nothing unexpected.
- `cat /sys/kernel/debug/devices_deferred` lists nothing that matters
  (`mtd_vendor_storage` is fine).

## 1. WiFi

```bash
dmesg | grep -iE 'mmc1|aic|wlan' | head
wpa_passphrase 'YourSSID' 'YourPassphrase' >> /etc/wpa_supplicant/wpa_supplicant.conf
ifup wlan0 && ip addr show wlan0
```

Pass: `wlan0` gets an address and the board answers SSH.

## 2. Memory

```bash
free -m
memtester 350M 1
```

Pass: memtester reports no failures. RevA shows about 512 MB in `free` (one
DRAM is unreachable). **RevB should show about 1 GB**: that checks the
chip-select fix.

## 3. SPI NOR and buttons

```bash
mtdinfo /dev/mtd0            # 8 MiB, 4 KiB erase blocks
evtest                       # pick gpio-keys, press BT pairing: KEY_BLUETOOTH
evtest                       # pick the adc-keys device, press the same button: KEY_RESTART
evtest                       # pick rk809 pwrkey, press the PMIC power key: KEY_POWER
```

The BT pairing button also drives the recovery key input, so one press shows
up on both devices ([KNOWN-ISSUES.md](KNOWN-ISSUES.md)).

The button marked RST on RevA is the PMIC power key, and the one marked PWR is
the SoC reset. Pressing the SoC reset reboots the board at once.

## 4. LEDs

```bash
ls /sys/class/leds
for l in /sys/class/leds/*; do echo "$l"; echo 1 > "$l/brightness"; sleep 0.5; echo 0 > "$l/brightness"; done
```

Pass: each LED lights in turn, in the colour its name says. RevB names are
green, red and blue.

## 5. HDMI capture and audio in

Connect an HDMI source at 1080p60.

```bash
rk628-capture info           # the source's timing
rk628-capture frames 300     # 300 frames at about 60 fps
rk628-capture audio 5        # then: aplay /tmp/hdmi-in.wav, or copy it off
```

Pass: 300 frames with no errors, and the WAV holds the source's audio.

## 6. HDMI out

```bash
modetest -M rockchip -c | grep -E 'connected|modes' | head
speaker-test -D hw:rockchiphdmi,0 -c 2 -t sine -l 1
```

Pass: the monitor shows the console and plays the tone.

## 7. Wired Ethernet (RevB only)

```bash
ip link                      # eth0 (the CPU port), lan1, lan2
ip addr show lan1
```

Pass: a cable in either RJ45 jack gets an address, and the green LED on that
same jack blinks with traffic. This checks the RGMII crossover and the LED fix.
If the link comes up but drops packets, tune `tx_delay` and `rx_delay` in the
GMAC1 node.

## 8. USB

```bash
hid-gadget.sh up             # USB-C port to a PC: keyboard and mouse
hid-gadget.sh test           # types "hello", Enter, and moves the mouse on the PC
hid-gadget.sh down
lsusb                        # with a device in the USB host port
```

Pass: the PC sees "RK3566 KVM HID" (1d6b:0104), the text appears, and a USB
device on the host port enumerates.

## 9. Bluetooth

```bash
bluetoothctl show
bluetoothctl --timeout 8 scan on
```

Pass: the adapter is listed and finds nearby devices.

## 10. Thermal

```bash
for z in /sys/class/thermal/thermal_zone*; do echo "$(cat $z/type) $(cat $z/temp)"; done
```
