#!/usr/bin/env bash
# Inicia a ISO do Menta OS numa máquina virtual QEMU.
# Uso: ./test-vm.sh [arquivo.iso] [uefi]
#   Instala o QEMU se faltar (Ubuntu/Mint). Cria um disco virtual de 25 GB
#   (menta-disk.qcow2) para você testar também a instalação.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ISO="${1:-$HERE/menta-os-1.0-amd64.iso}"
[ -f "$ISO" ] || { echo "ISO não encontrada: $ISO (rode sudo ./build.sh antes)"; exit 1; }
command -v qemu-system-x86_64 >/dev/null || sudo apt-get install -y qemu-system-x86 qemu-utils ovmf
DISK="$HERE/menta-disk.qcow2"
[ -f "$DISK" ] || qemu-img create -f qcow2 "$DISK" 25G
ACCEL=(); [ -w /dev/kvm ] && ACCEL=(-enable-kvm -cpu host)
FW=(); if [ "${2:-}" = uefi ]; then FW=(-bios /usr/share/ovmf/OVMF.fd); fi
exec qemu-system-x86_64 "${ACCEL[@]}" "${FW[@]}" -m 4096 -smp 2 \
  -drive file="$DISK",if=virtio -cdrom "$ISO" -boot d \
  -vga virtio -display default -device intel-hda -device hda-duplex \
  -nic user,model=virtio-net-pci
