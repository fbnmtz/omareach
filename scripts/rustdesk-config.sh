#!/usr/bin/env bash
set -euo pipefail
# Abre o RustDesk para configuração.
if command -v rustdesk >/dev/null 2>&1; then
  rustdesk >/dev/null 2>&1 &
  echo "RustDesk aberto."
else
  echo "RustDesk não está instalado. Execute rustdesk-install.sh primeiro."
  exit 1
fi
