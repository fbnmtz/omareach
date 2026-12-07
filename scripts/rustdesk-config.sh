#!/usr/bin/env bash
set -euo pipefail
# Launch RustDesk for configuration.
if command -v rustdesk >/dev/null 2>&1; then
  setsid -f rustdesk >/dev/null 2>&1
  echo "RustDesk launched."
else
  echo "RustDesk is not installed. Run rustdesk-install.sh first."
  exit 1
fi
