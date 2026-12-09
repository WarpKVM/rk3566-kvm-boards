#!/bin/bash
# USB HID keyboard + mouse gadget on the OTG port (usbdrd_dwc3, peripheral).
# Usage: hid-gadget.sh [up|down|test]
G=/sys/kernel/config/usb_gadget/kvm
up() {
  mountpoint -q /sys/kernel/config || mount -t configfs none /sys/kernel/config
  if [ -d $G ]; then echo "gadget already exists, UDC=$(cat $G/UDC)"; return 0; fi
  UDC=$(ls /sys/class/udc 2>/dev/null | head -1)
  [ -n "$UDC" ] || { echo "no UDC: is usbdrd_dwc3 up in peripheral mode? (dmesg | grep dwc3)"; return 1; }
  mkdir -p $G && cd $G || return 1
  echo 0x1d6b > idVendor; echo 0x0104 > idProduct; echo 0x0100 > bcdDevice; echo 0x0200 > bcdUSB
  mkdir -p strings/0x409
  echo "RK3566KVM0001" > strings/0x409/serialnumber; echo "Open hardware" > strings/0x409/manufacturer; echo "RK3566 KVM HID" > strings/0x409/product
  mkdir -p configs/c.1/strings/0x409
  echo "HID keyboard+mouse" > configs/c.1/strings/0x409/configuration; echo 250 > configs/c.1/MaxPower
  # boot keyboard: 8-byte reports (modifiers, reserved, 6 keys)
  mkdir -p functions/hid.kbd
  echo 1 > functions/hid.kbd/protocol; echo 1 > functions/hid.kbd/subclass; echo 8 > functions/hid.kbd/report_length
  printf '\x05\x01\x09\x06\xa1\x01\x05\x07\x19\xe0\x29\xe7\x15\x00\x25\x01\x75\x01\x95\x08\x81\x02\x95\x01\x75\x08\x81\x03\x95\x05\x75\x01\x05\x08\x19\x01\x29\x05\x91\x02\x95\x01\x75\x03\x91\x03\x95\x06\x75\x08\x15\x00\x25\x65\x05\x07\x19\x00\x29\x65\x81\x00\xc0' > functions/hid.kbd/report_desc
  # relative mouse: 4-byte reports (buttons, x, y, wheel)
  mkdir -p functions/hid.mouse
  echo 2 > functions/hid.mouse/protocol; echo 1 > functions/hid.mouse/subclass; echo 4 > functions/hid.mouse/report_length
  printf '\x05\x01\x09\x02\xa1\x01\x09\x01\xa1\x00\x05\x09\x19\x01\x29\x03\x15\x00\x25\x01\x95\x03\x75\x01\x81\x02\x95\x01\x75\x05\x81\x03\x05\x01\x09\x30\x09\x31\x09\x38\x15\x81\x25\x7f\x75\x08\x95\x03\x81\x06\xc0\xc0' > functions/hid.mouse/report_desc
  ln -sf $G/functions/hid.kbd configs/c.1/
  ln -sf $G/functions/hid.mouse configs/c.1/
  echo "$UDC" > UDC && echo "gadget bound to $UDC: /dev/hidg0 keyboard, /dev/hidg1 mouse"
}
down() {
  [ -d $G ] || { echo "no gadget"; return 0; }
  cd $G; echo "" > UDC 2>/dev/null
  rm -f configs/c.1/hid.kbd configs/c.1/hid.mouse
  rmdir configs/c.1/strings/0x409 configs/c.1 functions/hid.kbd functions/hid.mouse strings/0x409 2>/dev/null
  cd /; rmdir $G && echo "gadget removed"
}
test_type() {
  # types "hello" then Enter on the target, and wiggles the mouse
  for k in 0b 08 0f 0f 12 28; do
    printf "\x00\x00\x$k\x00\x00\x00\x00\x00" > /dev/hidg0; printf '\x00\x00\x00\x00\x00\x00\x00\x00' > /dev/hidg0; sleep 0.05
  done
  for i in 1 2 3 4 5; do printf '\x00\x14\x00\x00' > /dev/hidg1; sleep 0.05; done
  for i in 1 2 3 4 5; do printf '\x00\xec\x00\x00' > /dev/hidg1; sleep 0.05; done
  echo "sent: text hello + Enter, mouse right/left"
}
case "${1:-up}" in up) up;; down) down;; test) test_type;; *) echo "usage: $0 up|down|test";; esac
