#!/usr/bin/env bash
set -euo pipefail
# Configure xrdp. On Hyprland/Wayland, xrdp may not work as expected.
echo "xrdp targets X11; support on Hyprland/Wayland is limited."
echo "Consider using VNC (wayvnc) or RustDesk instead."
echo
if [[ -f /etc/xrdp/xrdp.ini ]]; then
  echo "Opening /etc/xrdp/xrdp.ini with sudoedit..."
  sudoedit /etc/xrdp/xrdp.ini
else
  echo "File /etc/xrdp/xrdp.ini not found. Install xrdp first."
fi
