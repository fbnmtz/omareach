#!/usr/bin/env bash
set -euo pipefail
# Install xrdp (AUR). Note: xrdp targets X11 and may be limited on Hyprland/Wayland.
if omarchy pkg aur accessible >/dev/null 2>&1; then
  omarchy pkg aur add xrdp
else
  echo "AUR unavailable. Install manually: yay -S xrdp"
  exit 1
fi
echo
echo "xrdp installed. Note: on Hyprland/Wayland, RDP support via xrdp is limited."
echo "Prefer VNC (wayvnc) or RustDesk for remote graphical access."
