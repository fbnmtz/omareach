#!/usr/bin/env bash
set -euo pipefail
# Install cloudflared (Cloudflare Tunnel) via Omarchy.
omarchy pkg add cloudflared
echo
echo "cloudflared installed. Run tunnel-config.sh for Cloudflare Tunnel or Pangolin (newt) setup."
