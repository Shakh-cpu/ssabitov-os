#!/usr/bin/env bash
# =====================================================================
#  Сборка ISO Ssabitov OS (archiso). Запускается на GitHub Actions
#  или на любой Arch Linux:  sudo pacman -S archiso git && sudo ./build.sh
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Запусти от root: sudo ./build.sh"; exit 1; }
command -v mkarchiso >/dev/null || { echo "Нет archiso: sudo pacman -S archiso"; exit 1; }

WORK=/tmp/ssabitov-work
OUT=$PWD/out
PROFILE=$PWD/build/profile
ROOT=$PROFILE/airootfs
rm -rf "$PROFILE" "$WORK"; mkdir -p "$PROFILE" "$OUT"

# ---------- 1. стандартный профиль + наши файлы ----------
cp -r /usr/share/archiso/configs/releng/. "$PROFILE/"
cp -r overlay/airootfs/. "$ROOT/"
grep -v '^#' overlay/packages.extra | grep -v '^$' >> "$PROFILE/packages.x86_64"
sort -u -o "$PROFILE/packages.x86_64" "$PROFILE/packages.x86_64"
# grml-zsh-config кладёт свой /etc/skel/.zshrc и конфликтует с нашим
sed -i '/^grml-zsh-config$/d' "$PROFILE/packages.x86_64"

# ---------- 2. название ----------
sed -i 's/^iso_name=.*/iso_name="ssabitov"/; s/^iso_label=.*/iso_label="SSABITOV_$(date +%Y%m)"/; s/^iso_publisher=.*/iso_publisher="Ssabitov OS"/; s/^iso_application=.*/iso_application="Ssabitov OS Live"/' "$PROFILE/profiledef.sh"
# быстрая загрузка: меню без ожидания
find "$PROFILE" -path "*/loader/loader.conf" -exec sed -i 's/^timeout.*/timeout 1/' {} \;
find "$PROFILE" -name "*.cfg" -path "*syslinux*" -exec sed -i 's/^TIMEOUT .*/TIMEOUT 10/' {} \; 2>/dev/null || true
find "$PROFILE" \( -path "*/efiboot/loader/entries/*.conf" -o -path "*/syslinux/*.cfg" -o -path "*/grub/*.cfg" \) -exec sed -i 's/Arch Linux install medium/Ssabitov OS/g' {} \; 2>/dev/null || true

# ---------- 3. общие файлы оболочки ----------
cp "$ROOT/usr/share/ssabitov/qml/LockView.qml" "$ROOT/home/ssabitov/.config/quickshell/ssabitov/LockView.qml"
cp "$ROOT/usr/share/ssabitov/qml/LockView.qml" "$ROOT/etc/ssabitov/greeter/LockView.qml"
# новые пользователи (после установки) получают те же настройки
mkdir -p "$ROOT/etc/skel"
cp -r "$ROOT/home/ssabitov/." "$ROOT/etc/skel/"

# ---------- 4. live-пользователь (пароль: ssabitov) ----------
echo 'ssabitov:x:1000:1000:Ssabitov:/home/ssabitov:/usr/bin/zsh' >> "$ROOT/etc/passwd"
echo 'ssabitov:$6$ssabitovlive$wgiPo1WSDr1r4LL5X2WALuW.iFGg6kNO/nGXdYYTYTocnVbYZHe3pqwYHyFlzAw/I8VuelcVucr7hTMcq/8oB1:20000::::::' >> "$ROOT/etc/shadow"
echo 'ssabitov:x:1000:'  >> "$ROOT/etc/group"
echo 'ssabitov:!::'      >> "$ROOT/etc/gshadow"
# группы: wheel (sudo), audio, video, input — через systemd-sysusers
mkdir -p "$ROOT/etc/sysusers.d"
printf 'm ssabitov wheel\nm ssabitov audio\nm ssabitov video\nm ssabitov input\nm ssabitov storage\n' > "$ROOT/etc/sysusers.d/ssabitov-live.conf"

# ---------- 5. права ----------
perms='  ["/home/ssabitov"]="1000:1000:750"\n  ["/etc/sudoers.d"]="0:0:750"\n  ["/etc/sudoers.d/10-wheel"]="0:0:440"'
for f in "$ROOT"/usr/local/bin/ssabitov-*; do
  perms="$perms\n  [\"/usr/local/bin/$(basename "$f")\"]=\"0:0:755\""
done
sed -i "/^file_permissions=(/a\\$perms" "$PROFILE/profiledef.sh"

# ---------- 6. тема иконок WhiteSur (open source) ----------
if git clone -q --depth 1 https://github.com/vinceliuice/WhiteSur-icon-theme /tmp/whitesur; then
  mkdir -p "$ROOT/usr/share/icons"
  (cd /tmp/whitesur && bash install.sh -d "$ROOT/usr/share/icons") >/dev/null || echo "WhiteSur: ошибка установки"
  rm -rf /tmp/whitesur "$ROOT/usr/share/icons/WhiteSur-light"
else
  echo "WhiteSur: не скачалась, у приложений останутся стандартные иконки"
fi

# ---------- 7. часовой пояс, службы ----------
ln -sf /usr/share/zoneinfo/Asia/Almaty "$ROOT/etc/localtime"
W="$ROOT/etc/systemd/system/multi-user.target.wants"
mkdir -p "$W" "$ROOT/etc/systemd/system/bluetooth.target.wants" "$ROOT/etc/systemd/system/sockets.target.wants"
# сеть: NetworkManager вместо iwd + systemd-networkd (нужно для выбора Wi-Fi)
rm -f "$W/iwd.service" "$W/systemd-networkd.service" \
      "$ROOT/etc/systemd/system/sockets.target.wants/systemd-networkd.socket" \
      "$ROOT/etc/systemd/system/network-online.target.wants/systemd-networkd-wait-online.service"
ln -sf /usr/lib/systemd/system/NetworkManager.service "$W/NetworkManager.service"
ln -sf /usr/lib/systemd/system/bluetooth.service      "$ROOT/etc/systemd/system/bluetooth.target.wants/bluetooth.service"
ln -sf /usr/lib/systemd/system/nftables.service       "$W/nftables.service"
ln -sf /usr/lib/systemd/system/systemd-oomd.service   "$W/systemd-oomd.service"
ln -sf /usr/lib/systemd/system/vmtoolsd.service       "$W/vmtoolsd.service"
# ---------- 8. сборка ----------
mkarchiso -v -w "$WORK" -o "$OUT" "$PROFILE"
echo; echo "Готово: $(ls "$OUT"/*.iso)"
