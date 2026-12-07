#!/usr/bin/env bash
set -euo pipefail

service_id="${1:-}"

case "$service_id" in
  ssh)
    journalctl -u sshd.service --no-pager --output=short | less +G
    ;;
  tailscale)
    journalctl -u tailscaled.service --no-pager --output=short | less +G
    ;;
  wayvnc)
    {
      journalctl --user -u omareach-wayvnc.service --no-pager --output=short 2>/dev/null || true
      echo '---'
      journalctl --user -u wayvnc.service --no-pager --output=short 2>/dev/null || true
    } | less +G
    ;;
  rdp)
    journalctl -u xrdp.service --no-pager --output=short | less +G
    ;;
  rustdesk)
    {
      journalctl --user -u rustdesk.service --no-pager --output=short 2>/dev/null || true
      echo '---'
      journalctl -u rustdesk.service --no-pager --output=short 2>/dev/null || true
    } | less +G
    ;;
  sunshine)
    {
      journalctl --user -u omareach-sunshine.service --no-pager --output=short 2>/dev/null || true
      echo '---'
      journalctl --user -u sunshine.service --no-pager --output=short 2>/dev/null || true
    } | less +G
    ;;
  gliff)
    journalctl -u sshd.service --no-pager --output=short -g 'gliff' | less +G
    ;;
  hypr-rdp)
    {
      journalctl --user -u omareach-hypr-rdp.service --no-pager --output=short 2>/dev/null || true
      echo '---'
      journalctl --user -u hypr-rdp.service --no-pager --output=short 2>/dev/null || true
    } | less +G
    ;;
  tunnel)
    {
      journalctl -u cloudflared.service --no-pager --output=short 2>/dev/null || true
      echo '---'
      journalctl -u newt.service --no-pager --output=short 2>/dev/null || true
    } | less +G
    ;;
  *)
    echo "No logs configured for: $service_id" | less
    ;;
esac
