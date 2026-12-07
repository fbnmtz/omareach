#!/usr/bin/env bash
set -euo pipefail
# Open Sunshine Web UI and print firewall notes for Moonlight streaming.
if command -v xdg-open >/dev/null 2>&1; then
  setsid -f xdg-open "https://localhost:47990" >/dev/null 2>&1
fi
echo "Sunshine Web UI opened at https://localhost:47990 (if running)."
echo "For remote Moonlight streaming, allow Sunshine ports in ufw (or use Tailscale):"
echo "  sudo ufw allow 47984:47990/tcp"
echo "  sudo ufw allow 47998:48000/udp"
