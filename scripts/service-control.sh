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

write_wayvnc_unit() {
  install -d -m 755 "$HOME/.config/systemd/user"
  cat > "$HOME/.config/systemd/user/omareach-wayvnc.service" << UNIT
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
  case "$action" in
    start)
      ensure_wayvnc_config
      if ! validate_wayvnc_config "$HOME/.config/wayvnc/config"; then
        exit 1
      fi
      if [[ -f "$HOME/.config/systemd/user/omareach-wayvnc.service" ]]; then
        if ! grep -q 'wayvnc-preflight.sh' "$HOME/.config/systemd/user/omareach-wayvnc.service" 2>/dev/null; then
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
      systemctl --user stop omareach-wayvnc.service >/dev/null 2>&1 || true
      systemctl --user reset-failed omareach-wayvnc.service >/dev/null 2>&1 || true
      write_wayvnc_unit
      systemctl --user enable omareach-wayvnc.service
      ;;
    disable)
      systemctl --user disable omareach-wayvnc.service >/dev/null 2>&1 || true
      ;;
    migrate)
      unit_file="$HOME/.config/systemd/user/omareach-wayvnc.service"
      if [[ -f "$unit_file" ]] && ! grep -q 'wayvnc-preflight.sh' "$unit_file" 2>/dev/null; then
        write_wayvnc_unit
        echo "Migrated legacy omareach-wayvnc.service to include wayvnc-preflight.sh."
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
      install -d -m 755 "$HOME/.config/systemd/user"
      cat > "$HOME/.config/systemd/user/omareach-sunshine.service" << 'UNIT'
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
      install -d -m 755 "$HOME/.config/systemd/user"
      cat > "$HOME/.config/systemd/user/omareach-hypr-rdp.service" << 'UNIT'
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
