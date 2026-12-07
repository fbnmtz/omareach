#!/usr/bin/env bash
set -euo pipefail
# Setup notes for Cloudflare Tunnel (cloudflared) or Pangolin (newt).
echo "Tunnel setup (no port-forwarding required):"
echo
echo "Option A — Cloudflare Tunnel (cloudflared):"
echo "  1. Authenticate interactively: cloudflared tunnel login"
echo "  2. Create tunnel & config:   cloudflared tunnel create <name>"
echo "     Configure /etc/cloudflared/config.yml with a credentials-file (chmod 600)."
echo "  3. Or run with a protected token file (never pass tokens as CLI args):"
echo "     sudo install -m 600 /dev/stdin /etc/cloudflared/token"
echo "     cloudflared tunnel run --token-file /etc/cloudflared/token"
echo
echo "Option B — Pangolin (newt):"
echo "  Store credentials in a protected EnvironmentFile (chmod 600 /etc/newt/env)"
echo "  and enable newt.service."
