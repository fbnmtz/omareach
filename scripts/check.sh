#!/usr/bin/env bash
set -eu

json_escape() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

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
    not-found|"") enabled=unknown ;;
    *) enabled=unknown ;;
  esac
  local a
  a=$(systemctl is-active "$unit" 2>/dev/null || true)
  case "$a" in
    active|activating) active=active ;;
    inactive|failed|deactivating|unknown|not-found|"") active=inactive ;;
    *) active=inactive ;;
  esac
  if [ "$installed" = false ]; then
    enabled=unknown
    active=inactive
  fi
  printf '{"id":"%s","installed":%s,"enabled":"%s","active":"%s"}' \
    "$(json_escape "$id")" "$installed" "$(json_escape "$enabled")" "$(json_escape "$active")"
}

svc_wayvnc() {
  local installed=false enabled=unknown active=inactive
  if command -v wayvnc >/dev/null 2>&1; then installed=true; fi
  if pgrep -x wayvnc >/dev/null 2>&1; then active=active; fi
  local e
  e=$(systemctl --user is-enabled wayvnc 2>/dev/null || true)
  case "$e" in
    enabled|static|indirect|generated|alias) enabled=enabled ;;
    disabled|masked|transient|"") enabled=disabled ;;
    *) enabled=unknown ;;
  esac
  if [[ "$enabled" != "enabled" ]]; then
    e=$(systemctl --user is-enabled fgm-remotely-wayvnc 2>/dev/null || true)
    case "$e" in
      enabled|static|indirect|generated|alias) enabled=enabled ;;
      disabled|masked|transient|"") [[ "$enabled" == "unknown" ]] && enabled=disabled ;;
    esac
  fi
  if systemctl --user is-active wayvnc >/dev/null 2>&1 || systemctl --user is-active fgm-remotely-wayvnc >/dev/null 2>&1; then
    active=active
  fi
  printf '{"id":"wayvnc","installed":%s,"enabled":"%s","active":"%s"}' "$installed" "$(json_escape "$enabled")" "$(json_escape "$active")"
}

svc_rustdesk() {
  local installed=false enabled=unknown active=inactive
  if command -v rustdesk >/dev/null 2>&1; then installed=true; fi
  local e
  e=$(systemctl is-enabled rustdesk 2>/dev/null || true)
  case "$e" in
    enabled|static|indirect|generated|alias) enabled=enabled ;;
    disabled|masked|transient|"") enabled=disabled ;;
    *) e=$(systemctl --user is-enabled rustdesk 2>/dev/null || true)
       case "$e" in
         enabled|static|indirect|generated|alias) enabled=enabled ;;
         disabled|masked|transient|"") enabled=disabled ;;
         *) enabled=unknown ;;
       esac
       ;;
  esac
  if systemctl is-active rustdesk >/dev/null 2>&1 || systemctl --user is-active rustdesk >/dev/null 2>&1 || pgrep -x rustdesk >/dev/null 2>&1; then
    active=active
  fi
  printf '{"id":"rustdesk","installed":%s,"enabled":"%s","active":"%s"}' "$installed" "$(json_escape "$enabled")" "$(json_escape "$active")"
}

printf '['
svc_systemd ssh sshd.service sshd
printf ','
svc_systemd tailscale tailscaled.service tailscale
printf ','
svc_wayvnc
printf ','
svc_systemd rdp xrdp.service xrdp
printf ','
svc_rustdesk
printf ']'
