#!/usr/bin/env bash
# Запуск ISO в QEMU (Linux). На Windows — см. README (VirtualBox / VMware).
ISO=$(ls -t out/*.iso | head -n1)
qemu-system-x86_64 -enable-kvm -m 4G -smp 4 -cpu host \
  -device virtio-vga-gl -display gtk,gl=on \
  -cdrom "$ISO" -boot d
