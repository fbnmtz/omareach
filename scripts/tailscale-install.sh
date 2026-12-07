#!/usr/bin/env bash
set -euo pipefail
# Install Tailscale via Omarchy.
exec omarchy install service tailscale "$@"
