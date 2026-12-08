# Автозапуск рабочего стола Ssabitov на tty1
if [ -z "$WAYLAND_DISPLAY" ] && [ "$XDG_VTNR" = "1" ]; then
  exec /usr/local/bin/ssabitov-session
fi
