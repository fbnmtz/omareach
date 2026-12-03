#!/usr/bin/env bash
set -euo pipefail
# Instala xrdp (AUR). Nota: xrdp é mais voltado a X11 e pode ser limitado no Hyprland/Wayland.
if omarchy pkg aur accessible >/dev/null 2>&1; then
  omarchy pkg aur add xrdp
else
  echo "AUR indisponível. Instale manualmente: yay -S xrdp"
  exit 1
fi
echo
echo "xrdp instalado. Atenção: no Hyprland/Wayland o suporte RDP via xrdp é limitado."
echo "Prefira VNC (wayvnc) ou RustDesk para acesso gráfico remoto."
