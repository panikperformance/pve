#!/bin/bash
set -e

# Farben
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'

ISO="/tmp/proxmox-ve_9.0-1.iso"
DISK="/dev/vda"
MNT="/mnt/pve"

# Prüfen
echo -e "${RED}Achtung: ${DISK} wird überschrieben!${NC}"
read -p "Fortfahren? (j/N): " ans
[[ $ans =~ ^[Jj]$ ]] || exit 1
[[ -f $ISO ]] || { echo "ISO nicht gefunden: $ISO"; exit 1; }

# 1) Partitionstabelle + Partitionen
parted --script $DISK mklabel gpt
parted --script $DISK \
  mkpart ESP fat32 1MiB 513MiB name 1 boot set 1 boot on \
  mkpart primary ext4 513MiB 100% name 2 root

# 2) Formatieren
mkfs.vfat -F32 ${DISK}1
mkfs.ext4 ${DISK}2

# 3) Mounten
mkdir -p $MNT $MNT/boot/efi
mount ${DISK}2 $MNT
mount ${DISK}1 $MNT/boot/efi

# 4) ISO loopback mounten
mkdir -p /tmp/iso
mount -o loop $ISO /tmp/iso

# 5) Installer-Kernel + initrd kopieren
cp /tmp/iso/boot/linux26 /tmp/linux
cp /tmp/iso/boot/initrd.img /tmp/initrd

# 6) kexec installieren & neu booten in Installer
apt-get update -qq
apt-get install -y kexec-tools

echo -e "${GREEN}Starte Debian-Installer via kexec...${NC}"
kexec -l /tmp/linux \
  --initrd=/tmp/initrd \
  --command-line="root=/dev/ram0 ramdisk_size=150000 real_root=${DISK}2 rootfstype=ext4 cdrom-detect/try-usb=true cdrom-detect/try-usb-boot=true iommu=soft MODULES=depmod nomodeset console=ttyS0,115200n8 auto console=tty1"

kexec -e
