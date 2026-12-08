#!/usr/bin/env bash
# Сборка Ssabitov OS ISO. Запускать на Arch Linux (в виртуалке) от root:
#   sudo pacman -S archiso && sudo ./build.sh
set -euo pipefail
cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Запусти от root: sudo ./build.sh"; exit 1; }
command -v mkarchiso >/dev/null || { echo "Нет archiso: sudo pacman -S archiso"; exit 1; }

WORK=/tmp/ssabitov-work
OUT=$PWD/out
PROFILE=$PWD/build/profile
rm -rf "$PROFILE" "$WORK"; mkdir -p "$PROFILE" "$OUT"

# 1. берём стандартный профиль releng и накладываем свои файлы
cp -r /usr/share/archiso/configs/releng/. "$PROFILE/"
cp -r overlay/airootfs/. "$PROFILE/airootfs/"
grep -v '^#' overlay/packages.extra | grep -v '^$' >> "$PROFILE/packages.x86_64"

# 2. название ISO
sed -i 's/^iso_name=.*/iso_name="ssabitov"/' "$PROFILE/profiledef.sh"
sed -i 's/^iso_label=.*/iso_label="SSABITOV_$(date +%Y%m)"/' "$PROFILE/profiledef.sh"
sed -i 's/^iso_publisher=.*/iso_publisher="Ssabitov OS"/' "$PROFILE/profiledef.sh"
sed -i 's/^iso_application=.*/iso_application="Ssabitov OS Live"/' "$PROFILE/profiledef.sh"

# 3. пользователь ssabitov (без пароля, только для live-теста)
echo 'ssabitov:x:1000:1000::/home/ssabitov:/usr/bin/zsh' >> "$PROFILE/airootfs/etc/passwd"
echo 'ssabitov::14871::::::'                              >> "$PROFILE/airootfs/etc/shadow"
echo 'ssabitov:x:1000:'                                   >> "$PROFILE/airootfs/etc/group"
echo 'ssabitov:!::'                                       >> "$PROFILE/airootfs/etc/gshadow"

# 4. права на файлы
sed -i '/^file_permissions=(/a\  ["/home/ssabitov"]="1000:1000:750"\n  ["/usr/local/bin/ssabitov-stats"]="0:0:755"\n  ["/usr/local/bin/ssabitov-term"]="0:0:755"\n  ["/usr/local/bin/ssabitov-shell"]="0:0:755"\n  ["/usr/local/bin/ssabitov-wallpaper"]="0:0:755"' "$PROFILE/profiledef.sh"

# 5. сборка
mkarchiso -v -w "$WORK" -o "$OUT" "$PROFILE"
echo; echo "Готово: $(ls "$OUT"/*.iso)"
