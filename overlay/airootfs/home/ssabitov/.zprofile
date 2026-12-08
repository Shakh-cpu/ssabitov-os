# Автозапуск интерфейса Ssabitov на tty1
export QS_ICON_THEME=WhiteSur-dark
export TZ=Asia/Almaty
export PATH="/usr/local/bin:$PATH"
if [ -z "$WAYLAND_DISPLAY" ] && [ "$XDG_VTNR" = "1" ]; then
  if systemd-detect-virt -q 2>/dev/null; then
    # виртуальная машина: без аппаратного OpenGL
    export WLR_RENDERER=pixman WLR_NO_HARDWARE_CURSORS=1
    export QT_QUICK_BACKEND=software XDG_CURRENT_DESKTOP=sway
    exec sway
  else
    exec Hyprland
  fi
fi
