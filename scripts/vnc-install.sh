#!/usr/bin/env bash
set -euo pipefail
# Install wayvnc (VNC server for Wayland/Hyprland).
omarchy pkg add wayvnc
echo
echo "wayvnc installed. Run vnc-config.sh to create/edit its configuration."
