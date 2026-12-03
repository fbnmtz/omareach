#!/usr/bin/env bash
set -euo pipefail
# Instala wayvnc (servidor VNC para Wayland/Hyprland).
omarchy pkg add wayvnc
echo
echo "wayvnc instalado. Execute vnc-config.sh para criar/editar a configuração."
