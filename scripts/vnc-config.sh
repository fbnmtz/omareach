#!/usr/bin/env bash
set -euo pipefail

config_dir="$HOME/.config/wayvnc"
config_file="$config_dir/config"
mkdir -p "$config_dir"

if [[ ! -f "$config_file" ]]; then
  cat > "$config_file" << 'CFG'
address=127.0.0.1
port=5900
enable_auth=false
CFG
  echo "Created default config at $config_file"
  echo "Default is localhost-only (127.0.0.1). Change address to 0.0.0.0 or your Tailscale IP for remote access."
  echo
fi

"${EDITOR:-nano}" "$config_file"
