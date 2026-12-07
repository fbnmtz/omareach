#!/usr/bin/env bash
# Shared helper functions for OmaReach scripts.

# Escape backslashes, double quotes, and control characters for JSON string literals.
json_escape() {
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "${1-}" | jq -Rsa . | sed 's/^"//; s/"$//'
    return
  fi
  local s="${1-}"
  s=${s//\\/\\\\}
  s=${s//\"/\\\"}
  s=${s//$'\n'/\\n}
  s=${s//$'\r'/\\r}
  s=${s//$'\t'/\\t}
  printf '%s' "$s"
}

# Count matching current-boot journal entries for a systemd unit.
journal_count() {
  local scope="$1" unit="$2" pattern="$3" count=""
  if [[ "$scope" == "user" ]]; then
    count=$({ journalctl --user -u "$unit" -b --no-pager --output=cat -g "$pattern" 2>/dev/null | wc -l | tr -d ' '; } || true)
  else
    count=$({ journalctl -u "$unit" -b --no-pager --output=cat -g "$pattern" 2>/dev/null | wc -l | tr -d ' '; } || true)
  fi
  [[ "$count" =~ ^[0-9]+$ ]] || count="0"
  printf '%s' "$count"
}

# Refuse if any given path is a symlink.
refuse_symlink() {
  local p
  for p in "$@"; do
    if [[ -L "$p" ]]; then
      echo "Refused: $p is a symlink." >&2
      return 1
    fi
  done
  return 0
}

# Validate WayVNC config: remote listeners require authentication and protected transport.
validate_wayvnc_config() {
  local cfg="${1:-$HOME/.config/wayvnc/config}"
  refuse_symlink "$cfg" || return 1
  [[ -f "$cfg" ]] || return 1

  local addr="" auth="" user="" pass="" pam="" cert="" key="" rsa_key=""
  addr=$(grep -E '^[[:space:]]*address=' "$cfg" | tail -n1 | cut -d= -f2- | tr -d '[:space:]' || true)
  auth=$(grep -E '^[[:space:]]*enable_auth=' "$cfg" | tail -n1 | cut -d= -f2- | tr -d '[:space:]' || true)
  user=$(grep -E '^[[:space:]]*username=' "$cfg" | tail -n1 | cut -d= -f2- | tr -d '[:space:]' || true)
  pass=$(grep -E '^[[:space:]]*password=' "$cfg" | tail -n1 | cut -d= -f2- | tr -d '[:space:]' || true)
  pam=$(grep -E '^[[:space:]]*enable_pam=' "$cfg" | tail -n1 | cut -d= -f2- | tr -d '[:space:]' || true)
  cert=$(grep -E '^[[:space:]]*certificate_file=' "$cfg" | tail -n1 | cut -d= -f2- | tr -d '[:space:]' || true)
  key=$(grep -E '^[[:space:]]*private_key_file=' "$cfg" | tail -n1 | cut -d= -f2- | tr -d '[:space:]' || true)
  rsa_key=$(grep -E '^[[:space:]]*rsa_private_key_file=' "$cfg" | tail -n1 | cut -d= -f2- | tr -d '[:space:]' || true)

  addr="${addr:-127.0.0.1}"
  # Loopback listeners are safe locally.
  if [[ "$addr" == "127.0.0.1" || "$addr" == "::1" || "$addr" == "localhost" ]]; then
    return 0
  fi

  # Remote listener requires authentication.
  if [[ "$auth" != "true" ]]; then
    echo "Refused: remote WayVNC address ($addr) requires enable_auth=true." >&2
    return 1
  fi
  if [[ "$pam" != "true" && ( -z "$user" || -z "$pass" ) ]]; then
    echo "Refused: remote WayVNC address ($addr) requires username and password (or enable_pam=true)." >&2
    return 1
  fi

  # Remote listener requires protected transport (active Tailscale interface IP or readable TLS key/cert).
  local protected=false
  if [[ -n "$cert" && -n "$key" && -r "$cert" && -r "$key" ]] || [[ -n "$rsa_key" && -r "$rsa_key" ]]; then
    protected=true
  elif is_active_tailscale_ip "$addr"; then
    protected=true
  fi

  if [[ "$protected" != "true" ]]; then
    echo "Refused: remote WayVNC address ($addr) requires an active Tailscale interface IP or readable TLS certificate_file/private_key_file." >&2
    return 1
  fi

  return 0
}

# Return 0 only if addr is assigned to an active Tailscale interface and Tailscale is Running.
is_active_tailscale_ip() {
  local addr="${1:-}"
  [[ -n "$addr" ]] || return 1
  command -v tailscale >/dev/null 2>&1 || return 1

  local ts_json="" backend=""
  ts_json=$(tailscale status --json 2>/dev/null || true)
  [[ -n "$ts_json" ]] || return 1
  backend=$(printf '%s' "$ts_json" | jq -r '.BackendState // ""' 2>/dev/null || true)
  [[ "$backend" == "Running" ]] || return 1

  # Confirm the IP is in Tailscale's own reported TailscaleIPs.
  if ! printf '%s' "$ts_json" | jq -e --arg ip "$addr" '(.TailscaleIPs // []) | index($ip) != null' >/dev/null 2>&1; then
    return 1
  fi

  # Confirm the IP is actively assigned on a local Tailscale TUN interface (e.g. tailscale0).
  local iface=""
  for iface in /sys/class/net/tailscale*; do
    [[ -e "$iface" ]] || continue
    iface="${iface##*/}"
    if ip -o addr show dev "$iface" up 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | grep -Fxq "$addr"; then
      return 0
    fi
  done

  return 1
}
