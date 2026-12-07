#!/usr/bin/env bash
set -euo pipefail
# Install hypr-rdp (AUR) — native Rust RDP server for Hyprland/Wayland.
if omarchy pkg aur accessible >/dev/null 2>&1; then
  omarchy pkg aur add hypr-rdp
else
  echo "AUR unavailable. Install manually: yay -S hypr-rdp"
  exit 1
fi
echo
echo "hypr-rdp installed. Run hypr-rdp-config.sh to configure credentials and port."
