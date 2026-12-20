#!/usr/bin/env bash
# icons.sh КОРЕНЬ_ОБРАЗА КЭШ — второй проход оригинальных значков для Store.
# Первый проход (build.sh, store_icons) берёт значки из каталога Flathub. Здесь — для тех, у кого их там нет:
#   • программы из Arch (pacman) — значок из самого пакета (скачивается без установки);
#   • «dl»-программы (лаунчеры) — значок из их же jar/AppImage с сайта разработчика;
#   • Waydroid — из пакета, собранного в этой же сборке.
# Всё, что не вышло, просто пропускается: Store покажет плитку, а после установки программы — её собственный значок.
# Переменные: PC (команда pacman с нужным конфигом), AUR_REPO (папка с собранными пакетами AUR).
set -uo pipefail
ROOT=$1; CACHE=$2
PC=${PC:-pacman}
PICK=$ROOT/usr/local/bin/ssabitov-iconpick
STORE=$ROOT/usr/share/ssabitov/store
CAT=$STORE/catalog.js; DLTSV=$STORE/dl.tsv; DST=$STORE/icons
W=$(mktemp -d /var/tmp/ssb-icons.XXXXXX); trap 'rm -rf "$W"' EXIT
mkdir -p "$DST" "$CACHE" "$W/pkg"
command -v jq >/dev/null || { echo "icons: нет jq"; exit 1; }
cp -n "$CACHE"/*.png "$CACHE"/*.svg "$DST"/ 2>/dev/null || true

have() { [ -s "$DST/$1.png" ] || [ -s "$DST/$1.svg" ]; }
keep() {   # id — положить найденный значок в образ и в кэш сборок
  local e
  for e in png svg; do [ -s "$W/o.$e" ] && { cp "$W/o.$e" "$DST/$1.$e"; cp "$W/o.$e" "$CACHE/$1.$e"; rm -f "$W/o.$e"; return 0; }; done
  return 1
}
safe_url() { [[ "$1" =~ ^https://[A-Za-z0-9._~:/?#@!$\&()*+,\;=%-]+$ ]]; }
gh_asset() {
  local repo=${1%%#*} re=${1#*#}
  [[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || return 1
  curl -fsSL --proto '=https' --connect-timeout 20 "https://api.github.com/repos/$repo/releases/latest" 2>/dev/null \
    | jq -r --arg re "$re" '[.assets[]? | select(.name | test($re))][0].browser_download_url // empty'
}
fetch() { safe_url "$1" && curl -fL --proto '=https' --retry 2 --connect-timeout 20 --max-filesize 400000000 -A 'Mozilla/5.0 (X11; Linux x86_64) Ssabitov' -s -o "$2" "$1"; }

from_pkgfile() {   # id пакет-файл имя…
  local id=$1 f=$2 n; shift 2
  for n in "$@"; do [ -n "$n" ] && "$PICK" pkg "$f" "$n" "$W/o" 2>/dev/null && keep "$id" && return 0; done
  return 1
}
from_arch() {   # id пакет имя…
  local id=$1 pkg=$2; shift 2
  rm -f "$W/pkg"/*
  $PC -Swdd --noconfirm --cachedir "$W/pkg" -- "$pkg" >/dev/null 2>&1 || return 1
  local f; f=$(ls "$W/pkg"/*.pkg.tar.* 2>/dev/null | head -n1); [ -n "$f" ] || return 1
  from_pkgfile "$id" "$f" "$@"
}
from_dl() {   # id
  local id=$1 kind spec url f
  kind=$(awk -F'\t' -v i="$id" '$1==i{print $2}' "$DLTSV"); spec=$(awk -F'\t' -v i="$id" '$1==i{print $3}' "$DLTSV")
  case "$id" in fjord) kind=ghappimage; spec='unmojang/FjordLauncher#x86_64.*\.AppImage$' ;; esac   # у Fjord нет значка во Flathub
  case "$kind" in
    jar) url=$spec ;;
    ghjar|ghappimage) url=$(gh_asset "$spec") ;;
    android) f=$(ls "${AUR_REPO:-/nonexistent}"/waydroid-*.pkg.tar.* 2>/dev/null | grep -v -- '-debug-' | head -n1)
             [ -n "$f" ] && from_pkgfile "$id" "$f" waydroid; return ;;
    *) return 1 ;;
  esac
  [ -n "${url:-}" ] || return 1
  rm -rf "$W/dl"; mkdir -p "$W/dl"
  fetch "$url" "$W/dl/file" || return 1
  case "$kind" in
    ghappimage) "$PICK" appimage "$W/dl/file" "$W/o" 2>/dev/null ;;
    *) if ! unzip -l "$W/dl/file" 2>/dev/null | grep -q 'META-INF/MANIFEST.MF'; then   # сайт мог отдать zip с jar внутри
         mkdir -p "$W/dl/x"; unzip -qo "$W/dl/file" -d "$W/dl/x" 2>/dev/null; f=$(find "$W/dl/x" -name '*.jar' -type f | head -n1)
         [ -n "$f" ] && mv -f "$f" "$W/dl/file"
       fi
       "$PICK" jar "$W/dl/file" "$W/o" 2>/dev/null ;;
  esac && keep "$id"
}

ok=0; miss=""
while IFS=$'\t' read -r src id icon; do
  have "$id" && continue
  rm -f "$W"/o.png "$W"/o.svg
  case "$src" in
    pacman) from_arch "$id" "$id" "$icon" "$id" ;;
    dl)     from_dl "$id" ;;
    *)      false ;;
  esac && ok=$((ok + 1)) || miss="$miss $id"
done < <(sed -n 's/^    \({.*}\),\{0,1\}$/\1/p' "$CAT" | jq -r 'select(.src != "web") | [.src, .id, (.icon // "")] | @tsv')
echo "icons: добавлено значков — $ok; всего в образе $(ls "$DST" | wc -l)"
[ -n "$miss" ] && echo "icons: не нашлось (Store покажет запасную плитку):$miss"
exit 0
