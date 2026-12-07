#!/usr/bin/env bash
set -euo pipefail

config_dir="$HOME/.config/wayvnc"
config_file="$config_dir/config"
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
echo "  - address=127.0.0.1 only accepts local connections (remote PCs will fail/timeout)."
echo "  - For Tailscale or LAN access, set address=<tailscale-ip> or 0.0.0.0 and configure username/password."
if command -v tailscale >/dev/null 2>&1; then
  ts_ip=$(tailscale ip -4 2>/dev/null | head -n1 || true)
  [[ -n "$ts_ip" ]] && echo "  - Detected Tailscale IPv4: $ts_ip"
fi
echo

chmod 600 "$config_file"
read -r -a editor_cmd <<< "${EDITOR:-nano}"
"${editor_cmd[@]}" "$config_file"

bind_addr=$(grep -E '^[[:space:]]*address=' "$config_file" | tail -n1 | cut -d= -f2- | tr -d '[:space:]' || true)
bind_port=$(grep -E '^[[:space:]]*port=' "$config_file" | tail -n1 | cut -d= -f2- | tr -d '[:space:]' || true)
bind_port="${bind_port:-5900}"

if [[ "$bind_addr" == "127.0.0.1" || -z "$bind_addr" ]]; then
  echo
  echo "Warning: wayvnc is still bound to localhost ($bind_addr:$bind_port). Remote PCs cannot connect."
else
  if grep -Eq '^[[:space:]]*enable_auth=false' "$config_file"; then
    echo
    echo "Security warning: enable_auth=false with non-localhost address ($bind_addr)!"
  fi
  echo
  echo "If remote connections still timeout, allow port $bind_port in your firewall:"
  echo "  Tailscale only: sudo ufw allow in on tailscale0 to any port $bind_port proto tcp"
  echo "  LAN / all:      sudo ufw allow $bind_port/tcp"
fi

if systemctl --user is-active --quiet omareach-wayvnc.service 2>/dev/null; then
  systemctl --user restart omareach-wayvnc.service
  echo "Restarted omareach-wayvnc.service to apply changes."
elif systemctl --user is-active --quiet wayvnc.service 2>/dev/null; then
  systemctl --user restart wayvnc.service
  echo "Restarted wayvnc.service to apply changes."
fi
