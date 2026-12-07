#!/usr/bin/env bash
set -euo pipefail
# Open the Tailscale admin console. To connect this node, run: sudo tailscale up
if command -v xdg-open >/dev/null 2>&1; then
  setsid -f xdg-open "https://login.tailscale.com/admin/machines" >/dev/null 2>&1
fi
echo "Tailscale admin console opened (if available)."
echo "To authenticate/connect this node: sudo tailscale up"
