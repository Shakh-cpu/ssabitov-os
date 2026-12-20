#!/usr/bin/env bash
# aur.sh ПАПКА_РЕПОЗИТОРИЯ пакет... — собирает пакеты из AUR (вместе с их AUR-зависимостями)
# в локальный репозиторий образа. Запускается в контейнере сборки от root; сборка идёт от
# обычного пользователя builder. Любая ошибка просто пропускает пакет — образ всё равно выпускается.
set -uo pipefail
REPO=$1; shift
mkdir -p "$REPO"
id builder >/dev/null 2>&1 || useradd -m builder
W=/tmp/aur-build; rm -rf "$W"; mkdir -p "$W"; chown builder "$W"
declare -A SEEN
build() {
  local name=$1 info deps d f
  [ -n "${SEEN[$name]:-}" ] && return 0
  SEEN[$name]=1
  echo "== AUR: $name"
  git clone -q --depth 1 "https://aur.archlinux.org/$name.git" "$W/$name" || return 1
  chown -R builder "$W/$name"
  info=$(cd "$W/$name" && su builder -c 'makepkg --printsrcinfo') || return 1
  deps=$(printf '%s\n' "$info" | sed -nE 's/^[[:space:]]*(make)?depends = //p' | sed -E 's/[<>=].*//' | sort -u)
  for d in $deps; do
    pacman -Qi "$d" >/dev/null 2>&1 && continue
    if pacman -Sp "$d" >/dev/null 2>&1; then pacman -S --needed --noconfirm --asdeps "$d" >/dev/null || return 1
    else build "$d" || return 1; fi
  done
  ( cd "$W/$name" && su builder -c 'makepkg -f --nodeps --noconfirm --skippgpcheck --nocheck' ) || return 1
  for f in "$W/$name"/*.pkg.tar.*; do
    [ -f "$f" ] || continue
    case "$f" in *-debug-*) continue ;; esac
    cp "$f" "$REPO/" && pacman -U --noconfirm --needed "$f" >/dev/null || return 1
  done
}
rc=0
for p in "$@"; do build "$p" || { echo "!! не собрался: $p"; rc=1; }; done
exit $rc
