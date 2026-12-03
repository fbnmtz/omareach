#!/usr/bin/env bash
set -euo pipefail
# Instala xrdp (RDP). Nota: xrdp é mais voltado a X11 e pode ser limitado no Hyprland/Wayland.
omarchy pkg add xrdp
echo
echo "xrdp instalado. Atenção: no Hyprland/Wayland o suporte RDP via xrdp é limitado."
echo "Prefira VNC (wayvnc) ou RustDesk para acesso gráfico remoto."
