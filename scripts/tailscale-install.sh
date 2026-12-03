#!/usr/bin/env bash
set -euo pipefail
# Instala Tailscale via Omarchy.
exec omarchy install service tailscale "$@"
