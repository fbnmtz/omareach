#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

# Configure hypr-rdp and show Wayland RDP firewall notes.
config_dir="$HOME/.config/hypr-rdp"
config_file="$config_dir/config.toml"
refuse_symlink "$config_dir" "$config_file"
install -d -m 700 "$config_dir"

if [[ ! -f "$config_file" ]]; then
  (
    umask 077
    cat > "$config_file" << 'CFG'
# hypr-rdp configuration
bind = "127.0.0.1:3389"
CFG
  )
  echo "Created default config at $config_file (localhost-only)."
  echo "For Tailscale or LAN access, update bind and configure TLS/credentials."
  echo
fi

chmod 600 "$config_file"
read -r -a editor_cmd <<< "${EDITOR:-nano}"
"${editor_cmd[@]}" "$config_file"

echo
echo "If remote RDP connections timeout, allow port 3389/tcp in ufw:"
echo "  Tailscale only: sudo ufw allow in on tailscale0 to any port 3389 proto tcp"
echo "  LAN / all:      sudo ufw allow 3389/tcp"
