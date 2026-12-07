#!/usr/bin/env bash
set -euo pipefail
# Probe GPU/VA-API readiness and show Gliff (Hyprland over SSH) info.
if [[ "${1:-}" == "--open" ]]; then
  if command -v gliff >/dev/null 2>&1; then
    setsid -f gliff >/dev/null 2>&1
    echo "Gliff launched."
    exit 0
  fi
  echo "Gliff is not installed. Run: omarchy pkg add gliff"
  exit 1
fi

echo "Gliff streams your Hyprland session over SSH using GPU H.264 (no extra port)."
echo
if command -v gliff-probe >/dev/null 2>&1; then
  echo "Running gliff-probe:"
  gliff-probe || true
else
  echo "gliff-probe not found. Install gliff first: omarchy pkg add gliff"
fi
echo
echo "Ensure sshd is active, then connect from another PC with: gliff <user>@<host>"
