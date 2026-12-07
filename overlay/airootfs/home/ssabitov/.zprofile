# Автозапуск интерфейса Ssabitov на tty1
if [ -z "$WAYLAND_DISPLAY" ] && [ "$XDG_VTNR" = "1" ]; then
  exec Hyprland
fi
