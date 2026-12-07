#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

svc_systemd() {
  local id="$1" unit="$2" bin="$3"
  local installed=false enabled=unknown active=inactive
  if command -v "$bin" >/dev/null 2>&1 || systemctl cat "$unit" >/dev/null 2>&1; then
    installed=true
  fi
  local e
  e=$(systemctl is-enabled "$unit" 2>/dev/null || true)
  case "$e" in
    enabled|static|indirect|generated|alias) enabled=enabled ;;
    disabled|masked|transient) enabled=disabled ;;
    *) enabled=unknown ;;
  esac
  local a
  a=$(systemctl is-active "$unit" 2>/dev/null || true)
  case "$a" in
    active|activating) active=active ;;
    *) active=inactive ;;
  esac
  if [ "$installed" = false ]; then
    enabled=unknown
    active=inactive
  fi
  printf '{"id":"%s","installed":%s,"enabled":"%s","active":"%s"}' \
    "$(json_escape "$id")" "$installed" "$(json_escape "$enabled")" "$(json_escape "$active")"
}

svc_rustdesk() {
  local installed=false enabled=unknown active=inactive uid
  uid=$(id -u)
  if command -v rustdesk >/dev/null 2>&1; then installed=true; fi
  local e
  e=$(systemctl is-enabled rustdesk 2>/dev/null || true)
  case "$e" in
    enabled|static|indirect|generated|alias) enabled=enabled ;;
    disabled|masked|transient) enabled=disabled ;;
    *) enabled=unknown ;;
  esac
  if [[ "$enabled" == "unknown" ]]; then
    e=$(systemctl --user is-enabled rustdesk 2>/dev/null || true)
    case "$e" in
      enabled|static|indirect|generated|alias) enabled=enabled ;;
      disabled|masked|transient) enabled=disabled ;;
      *) enabled=unknown ;;
    esac
  fi
  if systemctl is-active rustdesk >/dev/null 2>&1 || systemctl --user is-active rustdesk >/dev/null 2>&1 || pgrep -u "$uid" -x rustdesk >/dev/null 2>&1; then
    active=active
  fi
  if [ "$installed" = false ]; then
    enabled=unknown
    active=inactive
  fi
  printf '{"id":"rustdesk","installed":%s,"enabled":"%s","active":"%s"}' "$installed" "$(json_escape "$enabled")" "$(json_escape "$active")"
}

svc_user_pair() {
  local id="$1" bin="$2" unit1="$3" unit2="$4"
  local installed=false enabled=unknown active=inactive uid
  uid=$(id -u)
  if command -v "$bin" >/dev/null 2>&1; then installed=true; fi
  if pgrep -u "$uid" -x "$bin" >/dev/null 2>&1; then active=active; fi
  local e
  e=$(systemctl --user is-enabled "$unit1" 2>/dev/null || true)
  case "$e" in
    enabled|static|indirect|generated|alias) enabled=enabled ;;
    disabled|masked|transient) enabled=disabled ;;
    *) enabled=unknown ;;
  esac
  if [[ "$enabled" != "enabled" && -n "$unit2" ]]; then
    e=$(systemctl --user is-enabled "$unit2" 2>/dev/null || true)
    case "$e" in
      enabled|static|indirect|generated|alias) enabled=enabled ;;
      disabled|masked|transient) [[ "$enabled" == "unknown" ]] && enabled=disabled ;;
    esac
  fi
  if systemctl --user is-active "$unit1" >/dev/null 2>&1 || { [[ -n "$unit2" ]] && systemctl --user is-active "$unit2" >/dev/null 2>&1; }; then
    active=active
  fi
  if [ "$installed" = false ]; then
    enabled=unknown
    active=inactive
  fi
  printf '{"id":"%s","installed":%s,"enabled":"%s","active":"%s"}' \
    "$(json_escape "$id")" "$installed" "$(json_escape "$enabled")" "$(json_escape "$active")"
}

svc_gliff() {
  local installed=false enabled=unknown active=inactive uid
  uid=$(id -u)
  if command -v gliff >/dev/null 2>&1 || command -v gliff-server >/dev/null 2>&1; then
    installed=true
  fi
  local e
  e=$(systemctl is-enabled sshd.service 2>/dev/null || true)
  case "$e" in
    enabled|static|indirect|generated|alias) enabled=enabled ;;
    disabled|masked|transient) enabled=disabled ;;
    *) enabled=unknown ;;
  esac
  if pgrep -u "$uid" -x gliff-server >/dev/null 2>&1 || pgrep -u "$uid" -x gliff >/dev/null 2>&1; then
    active=active
  fi
  if [ "$installed" = false ]; then
    enabled=unknown
    active=inactive
  fi
  printf '{"id":"gliff","installed":%s,"enabled":"%s","active":"%s"}' "$installed" "$(json_escape "$enabled")" "$(json_escape "$active")"
}

svc_tunnel() {
  local installed=false enabled=unknown active=inactive
  if command -v cloudflared >/dev/null 2>&1 || command -v newt >/dev/null 2>&1; then
    installed=true
  fi
  local u e
  for u in cloudflared.service newt.service; do
    e=$(systemctl is-enabled "$u" 2>/dev/null || true)
    case "$e" in
      enabled|static|indirect|generated|alias) enabled=enabled; break ;;
      disabled|masked|transient) [[ "$enabled" == "unknown" ]] && enabled=disabled ;;
    esac
  done
  if systemctl is-active cloudflared.service >/dev/null 2>&1 || systemctl is-active newt.service >/dev/null 2>&1 || pgrep -x cloudflared >/dev/null 2>&1 || pgrep -x newt >/dev/null 2>&1; then
    active=active
  fi
  if [ "$installed" = false ]; then
    enabled=unknown
    active=inactive
  fi
  printf '{"id":"tunnel","installed":%s,"enabled":"%s","active":"%s"}' "$installed" "$(json_escape "$enabled")" "$(json_escape "$active")"
}

printf '['
svc_systemd ssh sshd.service sshd
printf ','
svc_systemd tailscale tailscaled.service tailscale
printf ','
svc_user_pair wayvnc wayvnc wayvnc.service omareach-wayvnc.service
printf ','
svc_systemd rdp xrdp.service xrdp
printf ','
svc_rustdesk
printf ','
svc_user_pair sunshine sunshine sunshine.service omareach-sunshine.service
printf ','
svc_gliff
printf ','
svc_user_pair hypr-rdp hypr-rdp hypr-rdp.service omareach-hypr-rdp.service
printf ','
svc_tunnel
printf ']'
