#!/usr/bin/env bash
set -euo pipefail
# Install RustDesk.
omarchy pkg add rustdesk
echo
echo "RustDesk installed. Run rustdesk-config.sh or open the app to configure."
