#!/usr/bin/env bash
set -euo pipefail
# Setup notes for Cloudflare Tunnel (cloudflared) or Pangolin (newt).
echo "Tunnel setup (no port-forwarding required):"
echo
echo "Option A — Cloudflare Tunnel (cloudflared):"
echo "  1. Authenticate: cloudflared tunnel login"
echo "  2. Create/run:   cloudflared tunnel create <name>"
echo "  3. Service:      sudo cloudflared service install <token>"
echo
echo "Option B — Pangolin (newt):"
echo "  Install 'newt' and enable its systemd service with your Pangolin endpoint/secret."
