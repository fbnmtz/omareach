#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

service_id="${1:-}"
action="${2:-}"
uid=$(id -u)

run_polkit_systemctl() {
  local act="$1" unit="$2"
  local reason="OmaReach needs to $act $unit"
  local cmd=(systemctl "$act" "$unit")
  if command -v omarchy-shell >/dev/null 2>&1; then
    omarchy-shell -q omarchy.polkit expect "${cmd[*]}" "$reason" || true
  fi
  exec pkexec "${cmd[@]}"
}

ensure_wayvnc_config() {
  local config_dir="$HOME/.config/wayvnc"
  local config_file="$config_dir/config"
  refuse_symlink "$config_dir" "$config_file" || return 1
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
  fi
}

is_verified_legacy_wayvnc_unit() {
  local unit_file="$1"
  [[ -f "$unit_file" && ! -L "$unit_file" ]] || return 1
  local content legacy1 legacy2
  content=$(cat "$unit_file")
  legacy1="[Unit]
Description=OmaReach WayVNC
After=graphical-session.target

[Service]
ExecStart=/usr/bin/wayvnc
Restart=on-failure

[Install]
WantedBy=default.target"
  legacy2="[Unit]
Description=OmaReach WayVNC
After=graphical-session.target

[Service]
ExecStart=/usr/bin/wayvnc -v
Restart=on-failure

[Install]
WantedBy=default.target"
  [[ "$content" == "$legacy1" || "$content" == "$legacy2" ]]
}

write_wayvnc_unit() {
  local unit_dir="$HOME/.config/systemd/user"
  local unit_file="$unit_dir/omareach-wayvnc.service"
  if [[ -L "$unit_dir" || -L "$unit_file" ]]; then
    echo "Refused: $unit_file or its parent directory is a symlink." >&2
    return 1
  fi
  install -d -m 755 "$unit_dir"
  cat > "$unit_file" << UNIT
[Unit]
Description=OmaReach WayVNC
After=graphical-session.target

[Service]
ExecStartPre=/usr/bin/bash "$SCRIPT_DIR/wayvnc-preflight.sh"
ExecStart=/usr/bin/wayvnc -v
Restart=on-failure

[Install]
WantedBy=default.target
UNIT
  systemctl --user daemon-reload
}

case "$service_id" in
  ssh) unit="sshd.service" ;;
  tailscale) unit="tailscaled.service" ;;
  rdp) unit="xrdp.service" ;;
  tunnel)
    if systemctl cat newt.service >/dev/null 2>&1 && ! systemctl cat cloudflared.service >/dev/null 2>&1; then
      unit="newt.service"
    else
      unit="cloudflared.service"
    fi
    ;;
  wayvnc|rustdesk|sunshine|gliff|hypr-rdp) unit="" ;;
  *)
    echo "Unknown service: $service_id" >&2
    exit 1
    ;;
esac

case "$action" in
  start|stop|enable|disable|migrate) ;;
  *)
    echo "Unknown action: $action" >&2
    exit 1
    ;;
esac

if [[ "$service_id" == "wayvnc" ]]; then
  unit_file="$HOME/.config/systemd/user/omareach-wayvnc.service"
  case "$action" in
    start)
      ensure_wayvnc_config
      if ! validate_wayvnc_config "$HOME/.config/wayvnc/config"; then
        exit 1
      fi
      if [[ -L "$unit_file" ]]; then
        echo "Refused: $unit_file is a symlink." >&2
        exit 1
      fi
      if [[ -f "$unit_file" ]]; then
        if is_verified_legacy_wayvnc_unit "$unit_file"; then
          write_wayvnc_unit
        fi
        systemctl --user start omareach-wayvnc.service >/dev/null 2>&1
      else
        setsid -f systemd-run --user --unit=omareach-wayvnc --collect --quiet wayvnc -v >/dev/null 2>&1
      fi
      ;;
    stop)
      systemctl --user stop omareach-wayvnc.service >/dev/null 2>&1 || pkill -u "$uid" -x wayvnc || true
      ;;
    enable)
      ensure_wayvnc_config
      if ! validate_wayvnc_config "$HOME/.config/wayvnc/config"; then
        exit 1
      fi
      if [[ -L "$unit_file" ]]; then
        echo "Refused: $unit_file is a symlink." >&2
        exit 1
      fi
      systemctl --user stop omareach-wayvnc.service >/dev/null 2>&1 || true
      systemctl --user reset-failed omareach-wayvnc.service >/dev/null 2>&1 || true
      if [[ ! -f "$unit_file" ]] || is_verified_legacy_wayvnc_unit "$unit_file"; then
        write_wayvnc_unit
      fi
      systemctl --user enable omareach-wayvnc.service
      ;;
    disable)
      systemctl --user disable omareach-wayvnc.service >/dev/null 2>&1 || true
      ;;
    migrate)
      if [[ -L "$unit_file" ]]; then
        echo "Refused: $unit_file is a symlink." >&2
        exit 1
      fi
      if [[ ! -f "$unit_file" ]]; then
        exit 0
      fi
      if is_verified_legacy_wayvnc_unit "$unit_file"; then
        write_wayvnc_unit
        echo "Migrated legacy omareach-wayvnc.service to include wayvnc-preflight.sh."
      elif ! grep -q 'wayvnc-preflight.sh' "$unit_file" 2>/dev/null; then
        echo "Custom $unit_file detected; preserving without overwriting. Add ExecStartPre=/usr/bin/bash \"$SCRIPT_DIR/wayvnc-preflight.sh\" manually." >&2
      fi
      ;;
  esac
  exit 0
fi

if [[ "$service_id" == "rustdesk" ]]; then
  case "$action" in
    start)
      if command -v rustdesk >/dev/null 2>&1; then
        setsid -f rustdesk >/dev/null 2>&1
      fi
      ;;
    stop)
      systemctl --user stop rustdesk.service >/dev/null 2>&1 || pkill -u "$uid" -x rustdesk || true
      ;;
    enable|disable)
      systemctl --user "$action" rustdesk.service >/dev/null 2>&1 || run_polkit_systemctl "$action" rustdesk.service
      ;;
  esac
  exit 0
fi

if [[ "$service_id" == "sunshine" ]]; then
  case "$action" in
    start)
      if [[ -f "$HOME/.config/systemd/user/omareach-sunshine.service" ]]; then
        systemctl --user start omareach-sunshine.service >/dev/null 2>&1
      elif systemctl --user cat sunshine.service >/dev/null 2>&1; then
        systemctl --user start sunshine.service >/dev/null 2>&1
      else
        setsid -f systemd-run --user --unit=omareach-sunshine --collect --quiet sunshine >/dev/null 2>&1
      fi
      ;;
    stop)
      systemctl --user stop omareach-sunshine.service sunshine.service >/dev/null 2>&1 || pkill -u "$uid" -x sunshine || true
      ;;
    enable)
      local unit_dir="$HOME/.config/systemd/user"
      local sun_unit="$unit_dir/omareach-sunshine.service"
      refuse_symlink "$unit_dir" "$sun_unit"
      install -d -m 755 "$unit_dir"
      cat > "$sun_unit" << 'UNIT'
[Unit]
Description=OmaReach Sunshine
After=graphical-session.target

[Service]
ExecStart=/usr/bin/sunshine
Restart=on-failure

[Install]
WantedBy=default.target
UNIT
      systemctl --user stop omareach-sunshine.service >/dev/null 2>&1 || true
      systemctl --user reset-failed omareach-sunshine.service >/dev/null 2>&1 || true
      systemctl --user daemon-reload
      systemctl --user enable omareach-sunshine.service
      ;;
    disable)
      systemctl --user disable omareach-sunshine.service sunshine.service >/dev/null 2>&1 || true
      ;;
  esac
  exit 0
fi

if [[ "$service_id" == "hypr-rdp" ]]; then
  case "$action" in
    start)
      if [[ -f "$HOME/.config/systemd/user/omareach-hypr-rdp.service" ]]; then
        systemctl --user start omareach-hypr-rdp.service >/dev/null 2>&1
      else
        setsid -f systemd-run --user --unit=omareach-hypr-rdp --collect --quiet hypr-rdp >/dev/null 2>&1
      fi
      ;;
    stop)
      systemctl --user stop omareach-hypr-rdp.service hypr-rdp.service >/dev/null 2>&1 || pkill -u "$uid" -x hypr-rdp || true
      ;;
    enable)
      local unit_dir="$HOME/.config/systemd/user"
      local hrdp_unit="$unit_dir/omareach-hypr-rdp.service"
      refuse_symlink "$unit_dir" "$hrdp_unit"
      install -d -m 755 "$unit_dir"
      cat > "$hrdp_unit" << 'UNIT'
[Unit]
Description=OmaReach hypr-rdp
After=graphical-session.target

[Service]
ExecStart=/usr/bin/hypr-rdp
Restart=on-failure

[Install]
WantedBy=default.target
UNIT
      systemctl --user stop omareach-hypr-rdp.service >/dev/null 2>&1 || true
      systemctl --user reset-failed omareach-hypr-rdp.service >/dev/null 2>&1 || true
      systemctl --user daemon-reload
      systemctl --user enable omareach-hypr-rdp.service
      ;;
    disable)
      systemctl --user disable omareach-hypr-rdp.service hypr-rdp.service >/dev/null 2>&1 || true
      ;;
  esac
  exit 0
fi

if [[ "$service_id" == "gliff" ]]; then
  case "$action" in
    start)
      if command -v gliff >/dev/null 2>&1; then
        setsid -f gliff >/dev/null 2>&1
      fi
      ;;
    stop)
      pkill -u "$uid" -x gliff-server >/dev/null 2>&1 || pkill -u "$uid" -x gliff >/dev/null 2>&1 || true
      ;;
    enable|disable)
      # Gliff reuses sshd.service; autostart is managed on the SSH service itself.
      exit 0
      ;;
  esac
  exit 0
fi

[[ "$action" == "migrate" ]] && exit 0
run_polkit_systemctl "$action" "$unit"
