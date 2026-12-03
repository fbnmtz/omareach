#!/usr/bin/env bash
set -euo pipefail
# Configuração do xrdp. No Hyprland/Wayland, xrdp pode não funcionar como esperado.
echo "xrdp é mais voltado a X11; no Hyprland/Wayland o suporte é limitado."
echo "Considere usar VNC (wayvnc) ou RustDesk."
echo
if [[ -f /etc/xrdp/xrdp.ini ]]; then
  echo "Abrindo /etc/xrdp/xrdp.ini com sudoedit..."
  sudoedit /etc/xrdp/xrdp.ini
else
  echo "Arquivo /etc/xrdp/xrdp.ini não encontrado. Instale o xrdp primeiro."
fi
