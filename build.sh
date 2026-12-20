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
# список пакетов самой системы: Store их не показывает в «Установленных» и не даёт удалить
mkdir -p "$ROOT/usr/share/ssabitov"; cp "$PROFILE/packages.x86_64" "$ROOT/usr/share/ssabitov/base-packages"
# grml-zsh-config кладёт свой /etc/skel/.zshrc и конфликтует с нашим
sed -i '/^grml-zsh-config$/d' "$PROFILE/packages.x86_64"

# ---------- 1б. помощник песочницы (seccomp + ограниченный Wayland) ----------
pacman -S --needed --noconfirm gcc pkgconf wayland wayland-protocols libseccomp >/dev/null
sh src/build.sh "$ROOT/usr/local/bin/ssabitov-sbx"
# статистика панели — на C вместо shell-скрипта (ни одного дочернего процесса)
gcc -O2 -s -o "$ROOT/usr/local/bin/ssabitov-stats" src/stats/stats.c && echo "stats: C" || echo "stats: оставлен shell-скрипт"
rm -f src/security-context-v1-*

# ---------- 1б2. браузер Light: Rust + GTK4 + WebKitGTK (системный движок; Chrome/Chromium в системе нет) ----------
pacman -S --needed --noconfirm rust webkitgtk-6.0 gtk4 pkgconf
( cd src/light && CARGO_TARGET_DIR=/tmp/light-target cargo build --release --locked ) \
  || { echo "::error::Light не собрался — образ без браузера не выпускаем"; exit 1; }
install -Dm755 /tmp/light-target/release/light "$ROOT/usr/local/bin/ssabitov-light"
echo "Light: собран ($(du -h "$ROOT/usr/local/bin/ssabitov-light" | cut -f1))"

# ---------- 2. название ----------
sed -i 's/^iso_name=.*/iso_name="ssabitov"/; s/^iso_label=.*/iso_label="SSABITOV_$(date +%Y%m)"/; s/^iso_publisher=.*/iso_publisher="Ssabitov OS"/; s/^iso_application=.*/iso_application="Ssabitov OS Live"/' "$PROFILE/profiledef.sh"
# быстрая загрузка: меню без ожидания
find "$PROFILE" -path "*/loader/loader.conf" -exec sed -i 's/^timeout.*/timeout 1/' {} \;
find "$PROFILE" -name "*.cfg" -path "*syslinux*" -exec sed -i 's/^TIMEOUT .*/TIMEOUT 10/' {} \; 2>/dev/null || true
find "$PROFILE" \( -path "*/efiboot/loader/entries/*.conf" -o -path "*/syslinux/*.cfg" -o -path "*/grub/*.cfg" \) -exec sed -i 's/Arch Linux install medium/Ssabitov OS/g' {} \; 2>/dev/null || true

# экран не гасится сам и в консоли (live-режим)
find "$PROFILE" -path "*/efiboot/loader/entries/*.conf" -exec sed -i -E 's/^(options .*)$/\1 consoleblank=0 nowatchdog cow_spacesize=1G/' {} \; 2>/dev/null || true
find "$PROFILE" -path "*/syslinux/*.cfg" -exec sed -i -E 's/^([[:space:]]*APPEND .*)$/\1 consoleblank=0 cow_spacesize=1G/' {} \; 2>/dev/null || true
find "$PROFILE" -path "*/grub/*.cfg" -exec sed -i -E 's/^([[:space:]]*linux[[:space:]].*)$/\1 consoleblank=0 cow_spacesize=1G/' {} \; 2>/dev/null || true
# меню флешки: «Live» (по умолчанию) и «Install to disk» (сразу открывается установщик)
bash src/bootmenu.sh "$PROFILE" || echo "boot: меню не изменено"

# ---------- 3. общие файлы оболочки ----------
cp "$ROOT/usr/share/ssabitov/qml/LockView.qml" "$ROOT/home/ssabitov/.config/quickshell/ssabitov/LockView.qml"
cp "$ROOT/usr/share/ssabitov/qml/LockView.qml" "$ROOT/etc/ssabitov/greeter/LockView.qml"
# «Настройки» и встроенные приложения используют те же компоненты, что и оболочка
SH="$ROOT/home/ssabitov/.config/quickshell/ssabitov"
for c in Theme AppIcon Toggle SSlider; do cp "$SH/$c.qml" "$ROOT/usr/share/ssabitov/settings/$c.qml"; done
cp "$ROOT/usr/share/ssabitov/kit/AppWindow.qml" "$ROOT/usr/share/ssabitov/settings/AppWindow.qml"
for a in "$ROOT"/usr/share/ssabitov/app/*/ "$ROOT"/usr/share/ssabitov/store/ "$ROOT"/usr/share/ssabitov/installer/; do
  cp "$ROOT"/usr/share/ssabitov/kit/*.qml "$a"
  for c in Theme AppIcon Toggle SSlider; do cp "$SH/$c.qml" "$a"; done
done
# стандартные папки пользователя
for d in Desktop Documents Downloads Pictures Music Videos; do mkdir -p "$ROOT/home/ssabitov/$d"; done
# лишние ярлыки из пакетов не показываем (у нас свои приложения)
mkdir -p "$ROOT/usr/local/share/applications"
for f in foot footclient foot-server org.codeberg.dnkl.foot org.codeberg.dnkl.footclient org.codeberg.dnkl.foot-server wine winecfg wine-winecfg \
         avahi-discover bssh bvnc qv4l2 qvidcap lstopo xgps xgpsspeed vim nvim htop btop lf ranger nm-connection-editor \
         electron org.gnome.Extensions gcr-prompter gcr-viewer satty com.gabm.satty \
         lftp stoken-gui stoken-gui-small com.github.cernekee.stoken gvim qphotorec \
         assistant designer linguist qdbusviewer org.qt.assistant org.qt.designer org.qt.linguist org.qt.qdbusviewer \
         cmake-gui jconsole jshell xterm uxterm org.freedesktop.IBus.Setup ibus-setup \
         vim-gtk3 org.gnome.FileRoller yad-settings yad-icon-browser zenity flatpak; do
  printf '[Desktop Entry]\nType=Application\nName=%s\nNoDisplay=true\n' "$f" > "$ROOT/usr/local/share/applications/$f.desktop"
done
mkdir -p "$ROOT/etc/ssabitov"; printf 'ssabitov\nSsabitov\n' > "$ROOT/etc/ssabitov/user"
# графический установщик: в live-режиме запускается без пароля (на установленной системе этого файла нет)
printf '%%wheel ALL=(root) NOPASSWD: /usr/local/bin/ssabitov-install\n' > "$ROOT/etc/sudoers.d/30-ssabitov-live"
# Face ID: модели распознавания лиц на месте?
for m in face_detection_yunet_2023mar.onnx face_recognition_sface_2021dec.onnx; do
  [ -s "$ROOT/usr/share/ssabitov/face/$m" ] || { echo "::error::нет модели Face ID: $m"; exit 1; }
done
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
perms='  ["/home/ssabitov"]="1000:1000:750"\n  ["/home/ssabitov/Desktop"]="1000:1000:755"\n  ["/home/ssabitov/Documents"]="1000:1000:755"\n  ["/home/ssabitov/Downloads"]="1000:1000:755"\n  ["/home/ssabitov/Pictures"]="1000:1000:755"\n  ["/home/ssabitov/Music"]="1000:1000:755"\n  ["/home/ssabitov/Videos"]="1000:1000:755"\n  ["/etc/sudoers.d"]="0:0:750"\n  ["/etc/sudoers.d/10-wheel"]="0:0:440"\n  ["/etc/sudoers.d/20-ssabitov"]="0:0:440"\n  ["/etc/sudoers.d/30-ssabitov-live"]="0:0:440"'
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

# ---------- 6б. оригинальные значки программ для Store (из каталога Flathub) ----------
# Каталог Flathub содержит официальные значки программ (их дают сами разработчики).
# Кладём в образ значки всех программ витрины — Store показывает их сразу, даже без интернета.
store_icons() {
  pacman -S --needed --noconfirm flatpak jq >/dev/null 2>&1 || return 1
  export FLATPAK_USER_DIR=/tmp/ssb-flatpak
  timeout 300 flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo >/dev/null 2>&1 || return 1
  timeout 900 flatpak update --user --appstream flathub >/dev/null 2>&1 || return 1
  local src="$FLATPAK_USER_DIR/appstream/flathub/x86_64/active/icons/128x128" dst="$ROOT/usr/share/ssabitov/store/icons" n=0 id fh f
  [ -d "$src" ] || return 1
  mkdir -p "$dst"
  while IFS=$'\t' read -r id fh; do
    for f in ${fh//|/ }; do
      if [ -f "$src/$f.png" ]; then cp "$src/$f.png" "$dst/$id.png"; n=$((n + 1)); break; fi
    done
  done < <(sed -n 's/^    \({.*}\),\{0,1\}$/\1/p' "$ROOT/usr/share/ssabitov/store/catalog.js" | jq -r 'select(.fh) | [.id, .fh] | @tsv')
  echo "Store: оригинальных значков в образе — $n"
  rm -rf "$FLATPAK_USER_DIR"
}
store_icons || echo "Store: значки не скачались — Store возьмёт их из каталога Flathub на компьютере после подключения к интернету"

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
ln -sf /etc/systemd/system/ssabitov-mirrors.timer "$ROOT/etc/systemd/system/timers.target.wants/ssabitov-mirrors.timer"
# live: место в памяти для программ из Store — 75% ОЗУ вместо стандартных 256 МБ
ln -sf /etc/systemd/system/ssabitov-livecow.service "$W/ssabitov-livecow.service"
# защита и самовосстановление
ln -sf /etc/systemd/system/ssabitov-guard.service   "$W/ssabitov-guard.service"
ln -sf /etc/systemd/system/ssabitov-recover.service "$W/ssabitov-recover.service"
ln -sf /etc/systemd/system/ssabitov-repair.service  "$W/ssabitov-repair.service"
ln -sf /etc/systemd/system/ssabitov-avupdate.timer  "$ROOT/etc/systemd/system/timers.target.wants/ssabitov-avupdate.timer"
# защитный DNS: systemd-resolved (шифрованные запросы к Quad9) — NetworkManager отдаёт ему DNS сам
ln -sf /usr/lib/systemd/system/systemd-resolved.service "$W/systemd-resolved.service"
ln -sf /usr/lib/systemd/system/systemd-resolved.service "$ROOT/etc/systemd/system/dbus-org.freedesktop.resolve1.service"
ln -sf /run/systemd/resolve/stub-resolv.conf "$ROOT/etc/resolv.conf"
# pacman: качать до 10 пакетов одновременно (быстрее в разы на хорошем интернете)
sed -E 's/^#?ParallelDownloads.*/ParallelDownloads = 10/' "$PROFILE/pacman.conf" > "$ROOT/etc/pacman.conf"
grep -q '^ParallelDownloads' "$ROOT/etc/pacman.conf" || sed -i '/^\[options\]/a ParallelDownloads = 10' "$ROOT/etc/pacman.conf"
# быстрая загрузка: службы, которые только задерживают старт
for u in NetworkManager-wait-online.service reflector.service archlinux-keyring-wkd-sync.timer man-db.timer systemd-networkd-wait-online.service; do
  ln -sf /dev/null "$ROOT/etc/systemd/system/$u"
done
# ---------- 8. сборка ----------
mkarchiso -v -w "$WORK" -o "$OUT" "$PROFILE"
echo; echo "Готово: $(ls "$OUT"/*.iso)"
