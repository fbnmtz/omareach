#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

config_dir="$HOME/.config/wayvnc"
config_file="$config_dir/config"
refuse_symlink "$config_dir" "$config_file"
install -d -m 700 "$config_dir"

if [[ ! -f "$config_file" ]]; then
  (
    umask 077
    cat > "$config_file" << 'CFG'
address=127.0.0.1
port=5900
enable_auth=true
# username=your_username
# password=your_strong_password
CFG
  )
  echo "Created default config at $config_file (localhost-only, auth enabled)."
  echo
fi

echo "WayVNC remote access notes:"
echo "  - address=127.0.0.1 only accepts local connections."
echo "  - Remote listeners require enable_auth=true (username/password or enable_pam=true)"
echo "    AND a protected transport (Tailscale IP or TLS certificate_file/private_key_file)."
if command -v tailscale >/dev/null 2>&1; then
  ts_ip=$(tailscale ip -4 2>/dev/null | head -n1 || true)
  [[ -n "$ts_ip" ]] && echo "  - Detected Tailscale IPv4: $ts_ip"
fi
echo

chmod 600 "$config_file"
prev_cfg=$(cat "$config_file")
read -r -a editor_cmd <<< "${EDITOR:-nano}"
"${editor_cmd[@]}" "$config_file"
chmod 600 "$config_file"

if ! validate_wayvnc_config "$config_file"; then
  (
    umask 077
    printf '%s\n' "$prev_cfg" > "$config_file"
  )
  echo "Restored previous safe configuration at $config_file; running server was not restarted." >&2
  exit 1
fi

bind_addr=$(grep -E '^[[:space:]]*address=' "$config_file" | tail -n1 | cut -d= -f2- | tr -d '[:space:]' || true)
bind_port=$(grep -E '^[[:space:]]*port=' "$config_file" | tail -n1 | cut -d= -f2- | tr -d '[:space:]' || true)
bind_port="${bind_port:-5900}"

if [[ -n "$bind_addr" && "$bind_addr" != "127.0.0.1" && "$bind_addr" != "::1" && "$bind_addr" != "localhost" ]]; then
  echo
  echo "If remote connections timeout, allow port $bind_port in your firewall:"
  echo "  Tailscale only: sudo ufw allow in on tailscale0 to any port $bind_port proto tcp"
fi

if systemctl --user is-active --quiet omareach-wayvnc.service 2>/dev/null; then
  systemctl --user restart omareach-wayvnc.service
  echo "Restarted omareach-wayvnc.service to apply changes."
elif systemctl --user is-active --quiet wayvnc.service 2>/dev/null; then
  systemctl --user restart wayvnc.service
  echo "Restarted wayvnc.service to apply changes."
fi
