#!/usr/bin/env bash
set -euo pipefail

service_id="${1:-}"
lines="${2:-100}"
[[ "$lines" =~ ^[0-9]+$ ]] || lines=100

fetch_unit() {
  local scope="$1" unit="$2"
  if [[ "$scope" == "user" ]]; then
    journalctl --user -u "$unit" -n "$lines" --no-pager --no-hostname --output=short 2>/dev/null || true
  else
    journalctl -u "$unit" -n "$lines" --no-pager --no-hostname --output=short 2>/dev/null || true
  fi
}

case "$service_id" in
  ssh)
    fetch_unit system sshd.service
    ;;
  tailscale)
    fetch_unit system tailscaled.service
    ;;
  wayvnc)
    out=$(fetch_unit user omareach-wayvnc.service)
    if [[ -z "$out" || "$out" == *"-- No entries --"* ]]; then
      out=$(fetch_unit user wayvnc.service)
    fi
    printf '%s\n' "$out"
    ;;
  rdp)
    fetch_unit system xrdp.service
    ;;
  rustdesk)
    out=$(fetch_unit user rustdesk.service)
    if [[ -z "$out" || "$out" == *"-- No entries --"* ]]; then
      out=$(fetch_unit system rustdesk.service)
    fi
    printf '%s\n' "$out"
    ;;
  sunshine)
    out=$(fetch_unit user omareach-sunshine.service)
    if [[ -z "$out" || "$out" == *"-- No entries --"* ]]; then
      out=$(fetch_unit user sunshine.service)
    fi
    printf '%s\n' "$out"
    ;;
  gliff)
    fetch_unit system sshd.service | grep -i 'gliff' || true
    ;;
  hypr-rdp)
    out=$(fetch_unit user omareach-hypr-rdp.service)
    if [[ -z "$out" || "$out" == *"-- No entries --"* ]]; then
      out=$(fetch_unit user hypr-rdp.service)
    fi
    printf '%s\n' "$out"
    ;;
  tunnel)
    out=$(fetch_unit system cloudflared.service)
    if [[ -z "$out" || "$out" == *"-- No entries --"* ]]; then
      out=$(fetch_unit system newt.service)
    fi
    printf '%s\n' "$out"
    ;;
  *)
    echo "Unknown service: $service_id" >&2
    exit 1
    ;;
esac | grep -v '^-- No entries --$' | tail -n "$lines" || true
