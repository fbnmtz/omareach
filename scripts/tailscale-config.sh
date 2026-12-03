#!/usr/bin/env bash
set -euo pipefail
# Abre o painel admin do Tailscale. Para conectar este nó, use: sudo tailscale up
if command -v xdg-open >/dev/null 2>&1; then
  xdg-open "https://login.tailscale.com/admin/machines" >/dev/null 2>&1 &
fi
echo "Painel admin do Tailscale aberto (se disponível)."
echo "Para autenticar/conectar: sudo tailscale up"
