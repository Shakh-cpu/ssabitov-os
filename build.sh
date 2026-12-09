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

# ---------- 1б. помощник песочницы (seccomp + ограниченный Wayland) ----------
pacman -S --needed --noconfirm gcc pkgconf wayland wayland-protocols libseccomp >/dev/null
sh src/build.sh "$ROOT/usr/local/bin/ssabitov-sbx"
rm -f src/security-context-v1-*

# ---------- 1в. Google Chrome (из AUR); если не получилось — Chromium ----------
build_chrome() {
  id builder >/dev/null 2>&1 || useradd -m builder
  rm -rf /tmp/aur && mkdir -p /tmp/aur && chown builder /tmp/aur
  su builder -s /bin/sh -c "cd /tmp/aur && git clone -q --depth 1 https://aur.archlinux.org/google-chrome.git && cd google-chrome && makepkg --nodeps --noconfirm >/dev/null" || return 1
  rm -rf /tmp/ssabitov-repo && mkdir -p /tmp/ssabitov-repo
  cp /tmp/aur/google-chrome/*.pkg.tar.zst /tmp/ssabitov-repo/ || return 1
  repo-add -q /tmp/ssabitov-repo/ssabitov.db.tar.gz /tmp/ssabitov-repo/*.pkg.tar.zst || return 1
  printf '\n[ssabitov]\nSigLevel = Optional TrustAll\nServer = file:///tmp/ssabitov-repo\n' >> "$PROFILE/pacman.conf"
  echo google-chrome >> "$PROFILE/packages.x86_64"
}
if build_chrome; then echo "Chrome: собран из AUR"; else echo "Chrome не собрался — будет Chromium"; echo chromium >> "$PROFILE/packages.x86_64"; fi

# ---------- 2. название ----------
sed -i 's/^iso_name=.*/iso_name="ssabitov"/; s/^iso_label=.*/iso_label="SSABITOV_$(date +%Y%m)"/; s/^iso_publisher=.*/iso_publisher="Ssabitov OS"/; s/^iso_application=.*/iso_application="Ssabitov OS Live"/' "$PROFILE/profiledef.sh"
# быстрая загрузка: меню без ожидания
find "$PROFILE" -path "*/loader/loader.conf" -exec sed -i 's/^timeout.*/timeout 1/' {} \;
find "$PROFILE" -name "*.cfg" -path "*syslinux*" -exec sed -i 's/^TIMEOUT .*/TIMEOUT 10/' {} \; 2>/dev/null || true
find "$PROFILE" \( -path "*/efiboot/loader/entries/*.conf" -o -path "*/syslinux/*.cfg" -o -path "*/grub/*.cfg" \) -exec sed -i 's/Arch Linux install medium/Ssabitov OS/g' {} \; 2>/dev/null || true

# экран не гасится сам и в консоли (live-режим)
find "$PROFILE" -path "*/efiboot/loader/entries/*.conf" -exec sed -i -E 's/^(options .*)$/\1 consoleblank=0 nowatchdog/' {} \; 2>/dev/null || true
find "$PROFILE" -path "*/syslinux/*.cfg" -exec sed -i -E 's/^([[:space:]]*APPEND .*)$/\1 consoleblank=0/' {} \; 2>/dev/null || true
find "$PROFILE" -path "*/grub/*.cfg" -exec sed -i -E 's/^([[:space:]]*linux[[:space:]].*)$/\1 consoleblank=0/' {} \; 2>/dev/null || true

# ---------- 3. общие файлы оболочки ----------
cp "$ROOT/usr/share/ssabitov/qml/LockView.qml" "$ROOT/home/ssabitov/.config/quickshell/ssabitov/LockView.qml"
cp "$ROOT/usr/share/ssabitov/qml/LockView.qml" "$ROOT/etc/ssabitov/greeter/LockView.qml"
# «Настройки» и встроенные приложения используют те же компоненты, что и оболочка
SH="$ROOT/home/ssabitov/.config/quickshell/ssabitov"
for c in Theme AppIcon Toggle SSlider; do cp "$SH/$c.qml" "$ROOT/usr/share/ssabitov/settings/$c.qml"; done
cp "$ROOT/usr/share/ssabitov/kit/AppWindow.qml" "$ROOT/usr/share/ssabitov/settings/AppWindow.qml"
for a in "$ROOT"/usr/share/ssabitov/app/*/; do
  cp "$ROOT"/usr/share/ssabitov/kit/*.qml "$a"
  for c in Theme AppIcon Toggle SSlider; do cp "$SH/$c.qml" "$a"; done
done
# стандартные папки пользователя
for d in Desktop Documents Downloads Pictures Music Videos; do mkdir -p "$ROOT/home/ssabitov/$d"; done
# лишние ярлыки из пакетов не показываем (у нас свои приложения)
mkdir -p "$ROOT/usr/local/share/applications"
for f in foot footclient foot-server org.codeberg.dnkl.foot org.codeberg.dnkl.footclient org.codeberg.dnkl.foot-server wine winecfg wine-winecfg \
         avahi-discover bssh bvnc qv4l2 qvidcap lstopo xgps xgpsspeed vim nvim htop btop lf ranger nm-connection-editor \
         electron org.gnome.Extensions gcr-prompter gcr-viewer; do
  printf '[Desktop Entry]\nType=Application\nName=%s\nNoDisplay=true\n' "$f" > "$ROOT/usr/local/share/applications/$f.desktop"
done
mkdir -p "$ROOT/etc/ssabitov"; printf 'ssabitov\nSsabitov\n' > "$ROOT/etc/ssabitov/user"
# новые пользователи (после установки) получают те же настройки
mkdir -p "$ROOT/etc/skel"
cp -r "$ROOT/home/ssabitov/." "$ROOT/etc/skel/"

# ---------- 4. live-пользователь (пароль: 20110208) ----------
echo 'ssabitov:x:1000:1000:Ssabitov:/home/ssabitov:/usr/bin/zsh' >> "$ROOT/etc/passwd"
echo 'ssabitov:$6$ssabitov2011$YMpQE/qyXj/Tr08WnMXFGqwJ05IP2TCly24sp4pgl.kaI2DllASRUtR5dz3S9j3XBVYQrPVaj03XJnh/lL4Wu.:20000::::::' >> "$ROOT/etc/shadow"
echo 'ssabitov:x:1000:'  >> "$ROOT/etc/group"
echo 'ssabitov:!::'      >> "$ROOT/etc/gshadow"
# группы: wheel (sudo), audio, video, input — через systemd-sysusers
mkdir -p "$ROOT/etc/sysusers.d"
printf 'm ssabitov wheel\nm ssabitov audio\nm ssabitov video\nm ssabitov input\nm ssabitov storage\n' > "$ROOT/etc/sysusers.d/ssabitov-live.conf"

# ---------- 5. права ----------
perms='  ["/home/ssabitov"]="1000:1000:750"\n  ["/home/ssabitov/Desktop"]="1000:1000:755"\n  ["/home/ssabitov/Documents"]="1000:1000:755"\n  ["/home/ssabitov/Downloads"]="1000:1000:755"\n  ["/home/ssabitov/Pictures"]="1000:1000:755"\n  ["/home/ssabitov/Music"]="1000:1000:755"\n  ["/home/ssabitov/Videos"]="1000:1000:755"\n  ["/etc/sudoers.d"]="0:0:750"\n  ["/etc/sudoers.d/10-wheel"]="0:0:440"\n  ["/etc/sudoers.d/20-ssabitov"]="0:0:440"'
for f in "$ROOT"/usr/local/bin/ssabitov-* "$ROOT"/usr/local/bin/foot; do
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
mkdir -p "$ROOT/etc/systemd/system/timers.target.wants"
ln -sf /etc/systemd/system/ssabitov-autoupdate.timer "$ROOT/etc/systemd/system/timers.target.wants/ssabitov-autoupdate.timer"
# быстрая загрузка: службы, которые только задерживают старт
for u in NetworkManager-wait-online.service reflector.service archlinux-keyring-wkd-sync.timer man-db.timer systemd-networkd-wait-online.service; do
  ln -sf /dev/null "$ROOT/etc/systemd/system/$u"
done
# ---------- 8. сборка ----------
mkarchiso -v -w "$WORK" -o "$OUT" "$PROFILE"
echo; echo "Готово: $(ls "$OUT"/*.iso)"
