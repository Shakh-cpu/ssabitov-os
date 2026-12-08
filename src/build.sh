#!/bin/sh
# Сборка помощника песочницы (вызывается из ../build.sh). Нужны: gcc wayland wayland-protocols libseccomp
set -e
cd "$(dirname "$0")"
X=/usr/share/wayland-protocols/staging/security-context/security-context-v1.xml
wayland-scanner client-header "$X" security-context-v1-client-protocol.h
wayland-scanner private-code  "$X" security-context-v1-protocol.c
gcc -O2 -Wall -Wextra -D_FORTIFY_SOURCE=3 -fstack-protector-strong -fPIE -pie -Wl,-z,relro,-z,now \
    -o "${1:-ssabitov-sbx}" ssabitov-sbx.c security-context-v1-protocol.c $(pkg-config --cflags --libs wayland-client libseccomp)
