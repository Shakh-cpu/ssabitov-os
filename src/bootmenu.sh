#!/usr/bin/env bash
# =====================================================================
#  Меню загрузки флешки Ssabitov OS: два пункта
#     Ssabitov OS  |  Live             — работа с флешки (по умолчанию)
#     Ssabitov OS  |  Install to disk  — сразу открывается установщик
#  Правит все три загрузчика профиля archiso: systemd-boot (UEFI),
#  syslinux (старый BIOS) и GRUB (если он есть в профиле).
#  Названия — латиницей: шрифты загрузчиков не умеют кириллицу.
#  Запуск: src/bootmenu.sh <папка профиля>
#  Если файл устроен не так, как ожидалось, — его не трогаем (меню
#  останется прежним, а выбрать «Установить» можно и на рабочем столе).
# =====================================================================
set -u
P=${1:?папка профиля}
LIVE="Ssabitov OS  |  Live"
INST="Ssabitov OS  |  Install to disk"
ARG="ssabitov.mode=install"
WAIT=5     # секунд на выбор

# ---------- systemd-boot (UEFI) ----------
E="$P/efiboot/loader/entries"
if [ -d "$E" ]; then
  main=$(ls "$E"/*.conf 2>/dev/null | grep -v -i -E 'speech|memtest|shell|accessib' | grep -i linux | sort | head -n1)
  if [ -n "$main" ] && grep -q '^options' "$main"; then
    base=$(basename "$main" .conf)
    inst="$E/${base%%-*}z-ssabitov-install.conf"
    sed -E "s/^title.*/title    $INST/; s/^(options .*)$/\\1 $ARG/; s/^(sort-key[[:space:]]+)(.*)$/\\1\\2z/" "$main" > "$inst"
    sed -i -E "s/^title.*/title    $LIVE/" "$main"
    echo "boot: systemd-boot — $(basename "$main") + $(basename "$inst")"
  fi
  L="$P/efiboot/loader/loader.conf"
  [ -f "$L" ] && sed -i -E "s/^timeout.*/timeout $WAIT/" "$L"
fi

# ---------- syslinux (BIOS) ----------
for S in "$P"/syslinux/archiso_sys-linux.cfg "$P"/syslinux/archiso_sys.cfg; do
  [ -f "$S" ] || continue
  grep -q '^LABEL' "$S" && grep -q '^APPEND' "$S" || continue
  lin=$(grep -m1 '^LINUX' "$S"); ird=$(grep -m1 '^INITRD' "$S"); app=$(grep -m1 '^APPEND' "$S")
  [ -n "$lin" ] && [ -n "$app" ] || continue
  awk -v lin="$lin" -v ird="$ird" -v app="$app" -v arg="$ARG" -v live="$LIVE" -v inst="$INST" '
    function block() {
      print "LABEL ssabitovinstall"
      print "TEXT HELP"
      print "Install Ssabitov OS to the computer disk."
      print "ENDTEXT"
      print "MENU LABEL " inst
      print lin
      if (ird != "") print ird
      print app " " arg
      print ""
      done = 1
    }
    /^LABEL/ { labels++; if (labels == 2 && !done) block() }
    /^MENU LABEL/ && !renamed { print "MENU LABEL " live; renamed = 1; next }
    { print }
    END { if (!done) { print ""; block() } }' "$S" > "$S.new" && mv "$S.new" "$S"
  echo "boot: syslinux — $(basename "$S")"
  break
done
find "$P/syslinux" -name "*.cfg" -exec sed -i -E "s/^TIMEOUT .*/TIMEOUT $((WAIT * 10))/" {} \; 2>/dev/null

# ---------- GRUB (UEFI в новых версиях archiso, loopback) ----------
for G in "$P"/grub/grub.cfg "$P"/grub/loopback.cfg; do
  [ -f "$G" ] || continue
  grep -q '^menuentry' "$G" || continue
  awk -v arg="$ARG" -v live="$LIVE" -v inst="$INST" '
    function retitle(line, t) { sub(/"[^"]*"/, "\"" t "\"", line); return line }
    !seen && /^menuentry/ { inb = 1; seen = 1; n = 0; buf[n++] = $0; print retitle($0, live); next }
    inb {
      buf[n++] = $0; print
      if ($0 ~ /^}/) {
        inb = 0
        print ""
        for (i = 0; i < n; i++) {
          l = buf[i]
          if (i == 0) { l = retitle(l, inst); gsub(/--id[ =]+'\''[^'\'']*'\''/, "--id '\''ssabitovinstall'\''", l); gsub(/--id[ =]+[A-Za-z0-9_-]+/, "--id ssabitovinstall", l) }
          else if (l ~ /^[[:space:]]*linux[[:space:]]/) l = l " " arg
          print l
        }
      }
      next
    }
    { print }' "$G" > "$G.new" && mv "$G.new" "$G"
  sed -i -E "s/^([[:space:]]*(set )?timeout=)[0-9]+/\\1$WAIT/" "$G"
  echo "boot: grub — $(basename "$G")"
done
exit 0
