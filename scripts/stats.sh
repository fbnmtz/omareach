#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

fmt_elapsed() {
  local secs="$1"
  [[ "$secs" =~ ^[0-9]+$ ]] || { printf ''; return; }
  local y=$((secs / 31536000))
  local rem=$((secs % 31536000))
  local mo=$((rem / 2592000))
  rem=$((rem % 2592000))
  local d=$((rem / 86400))
  rem=$((rem % 86400))
  local h=$((rem / 3600))
  rem=$((rem % 3600))
  local m=$((rem / 60))
  local s=$((rem % 60))
  if (( y > 0 )); then
    printf '%dy%dmo%dd%dh' "$y" "$mo" "$d" "$h"
  elif (( mo > 0 )); then
    printf '%dmo%dd%dh%dm' "$mo" "$d" "$h" "$m"
  elif (( d > 0 )); then
    printf '%dd%dh%dm%ds' "$d" "$h" "$m" "$s"
  elif (( h > 0 )); then
    printf '%dh%dm%ds' "$h" "$m" "$s"
  elif (( m > 0 )); then
    printf '%dm%ds' "$m" "$s"
  else
    printf '%ds' "$s"
  fi
}

fmt_since() {
  local ts="$1"
  local epoch
  epoch=$(date -d "$ts" +%s 2>/dev/null || true)
  [[ -n "$epoch" ]] || { printf ''; return; }
  date -d "@$epoch" '+%Y/%m/%d - %H:%M:%S' 2>/dev/null || true
}

uptime_from_timestamp() {
  local ts="$1"
  local epoch now secs
  [[ -n "$ts" && "$ts" != "n/a" ]] || { printf '\t'; return; }
  epoch=$(date -d "$ts" +%s 2>/dev/null || true)
  [[ -n "$epoch" ]] || { printf '\t'; return; }
  now=$(date +%s)
  secs=$((now - epoch))
  (( secs < 0 )) && secs=0
  printf '%s\t%s' "$(fmt_elapsed "$secs")" "$(fmt_since "$ts")"
}

uptime_for_system() {
  local unit="$1" ts
  ts=$(systemctl show "$unit" -p ActiveEnterTimestamp --value 2>/dev/null || true)
  uptime_from_timestamp "$ts"
}

uptime_for_user() {
  local unit="$1" ts
  ts=$(systemctl --user show "$unit" -p ActiveEnterTimestamp --value 2>/dev/null || true)
  uptime_from_timestamp "$ts"
}

proc_uptime() {
  local pid="$1"
  [[ -n "$pid" ]] || { printf '\t'; return; }
  local etimes start_ts
  etimes=$(ps -p "$pid" -o etimes= 2>/dev/null | awk '{$1=$1;print}' || true)
  [[ "$etimes" =~ ^[0-9]+$ ]] || { printf '\t'; return; }
  start_ts=$(date -d "@$(( $(date +%s) - etimes ))" '+%Y/%m/%d - %H:%M:%S' 2>/dev/null || true)
  printf '%s\t%s' "$(fmt_elapsed "$etimes")" "$start_ts"
}

active_conns_port() {
  local port="$1"
  { ss -Htan state established "( sport = :$port or dport = :$port )" 2>/dev/null | wc -l | tr -d ' '; } || true
}

emit() {
  local id="$1" uptime="$2" since="$3" active="$4" total="$5" extra="$6"
  printf '{"id":"%s","uptime":"%s","uptimeSince":"%s","activeConnections":"%s","totalConnections":"%s","extra":"%s"}' \
    "$(json_escape "$id")" "$(json_escape "$uptime")" "$(json_escape "$since")" \
    "$(json_escape "$active")" "$(json_escape "$total")" "$(json_escape "$extra")"
}

split_uptime() {
  local raw="$1"
  UPTIME_ELAPSED="${raw%%$'\t'*}"
  UPTIME_SINCE="${raw#*$'\t'}"
  [[ "$UPTIME_SINCE" == "$raw" ]] && UPTIME_SINCE="" || true
}

ssh_stats() {
  local active total raw
  active=$(active_conns_port 22)
  total=$(journal_count system sshd.service 'Accepted ')
  raw=$(uptime_for_system sshd.service)
  split_uptime "$raw"
  emit "ssh" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$active" "$total" "port 22"
}

tailscale_stats() {
  local raw peers logins extra ts_json backend_state self_online
  raw=$(uptime_for_system tailscaled.service)
  split_uptime "$raw"
  peers="0"; logins="0"; extra=""
  logins=$(journal_count system tailscaled.service 'audit: SSH login:')
  if command -v tailscale >/dev/null 2>&1; then
    ts_json=$(tailscale status --json 2>/dev/null || true)
    if [[ -n "$ts_json" ]]; then
      backend_state=$(printf '%s' "$ts_json" | jq -r '.BackendState // ""' 2>/dev/null || true)
      self_online=$(printf '%s' "$ts_json" | jq -r '.Self.Online // false' 2>/dev/null || echo "false")
      if [[ "$backend_state" == "Running" && "$self_online" == "true" ]]; then
        peers=$(printf '%s' "$ts_json" | jq -r '[.Peer // {} | to_entries[] | select(.value.Active==true)] | length' 2>/dev/null || echo "0")
        extra=$(tailscale ip -4 2>/dev/null | head -n1 | awk '{$1=$1;print}' || true)
        extra="${extra:+ip $extra}"
      else
        peers="0"
        case "$backend_state" in
          NeedsLogin) extra="not logged in" ;;
          Stopped) extra="stopped" ;;
          "") extra="" ;;
          *) extra="$backend_state" ;;
        esac
      fi
    fi
  fi
  [[ -z "$peers" ]] && peers="0"
  emit "tailscale" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$peers" "$logins" "$extra"
}

vnc_stats() {
  local raw active pid uid total t1 t2
  uid=$(id -u)
  raw=$(uptime_for_user omareach-wayvnc.service)
  split_uptime "$raw"
  if [[ -z "$UPTIME_ELAPSED" ]]; then
    raw=$(uptime_for_user wayvnc.service)
    split_uptime "$raw"
  fi
  active=$(active_conns_port 5900)
  t1=$(journal_count user omareach-wayvnc.service '(?i)(new connection|new client connected|client connected|authenticated)')
  t2=$(journal_count user wayvnc.service '(?i)(new connection|new client connected|client connected|authenticated)')
  total=$((t1 + t2))
  pid=$(pgrep -u "$uid" -x wayvnc 2>/dev/null | head -n1 || true)
  if [[ -z "$UPTIME_ELAPSED" && -n "$pid" ]]; then
    raw=$(proc_uptime "$pid")
    split_uptime "$raw"
  fi
  emit "wayvnc" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$active" "$total" "port 5900"
}

rdp_stats() {
  local raw active total
  raw=$(uptime_for_system xrdp.service)
  split_uptime "$raw"
  active=$(active_conns_port 3389)
  total=$(journal_count system xrdp.service '(?i)(login successful|authenticated)')
  emit "rdp" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$active" "$total" "port 3389"
}

rustdesk_stats() {
  local raw active pid uid total t1 t2
  uid=$(id -u)
  raw=$(uptime_for_user rustdesk.service)
  split_uptime "$raw"
  if [[ -z "$UPTIME_ELAPSED" ]]; then
    raw=$(uptime_for_system rustdesk.service)
    split_uptime "$raw"
  fi
  pid=$(pgrep -u "$uid" -x rustdesk 2>/dev/null | head -n1 || true)
  active="0"
  [[ -n "$pid" ]] && active="1"
  t1=$(journal_count user rustdesk.service '(?i)(logged in|client connected|authenticated)')
  t2=$(journal_count system rustdesk.service '(?i)(logged in|client connected|authenticated)')
  total=$((t1 + t2))
  if [[ -z "$UPTIME_ELAPSED" && -n "$pid" ]]; then
    raw=$(proc_uptime "$pid")
    split_uptime "$raw"
  fi
  emit "rustdesk" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$active" "$total" "${pid:+pid $pid}"
}

sunshine_stats() {
  local raw active pid uid total t1 t2
  uid=$(id -u)
  raw=$(uptime_for_user omareach-sunshine.service)
  split_uptime "$raw"
  if [[ -z "$UPTIME_ELAPSED" ]]; then
    raw=$(uptime_for_user sunshine.service)
    split_uptime "$raw"
  fi
  active=$(active_conns_port 47989)
  t1=$(journal_count user omareach-sunshine.service '(?i)(client connected|authenticated|stream started)')
  t2=$(journal_count user sunshine.service '(?i)(client connected|authenticated|stream started)')
  total=$((t1 + t2))
  pid=$(pgrep -u "$uid" -x sunshine 2>/dev/null | head -n1 || true)
  if [[ -z "$UPTIME_ELAPSED" && -n "$pid" ]]; then
    raw=$(proc_uptime "$pid")
    split_uptime "$raw"
  fi
  emit "sunshine" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$active" "$total" "port 47990"
}

gliff_stats() {
  local raw active pid uid total
  uid=$(id -u)
  UPTIME_ELAPSED=""; UPTIME_SINCE=""
  pid=$(pgrep -u "$uid" -x gliff-server 2>/dev/null | head -n1 || true)
  [[ -z "$pid" ]] && pid=$(pgrep -u "$uid" -x gliff 2>/dev/null | head -n1 || true)
  active=$(pgrep -u "$uid" -x gliff-server 2>/dev/null | wc -l | tr -d ' ' || echo "0")
  [[ "$active" =~ ^[0-9]+$ ]] || active="0"
  total=$(journal_count system sshd.service 'gliff-server')
  if [[ -n "$pid" ]]; then
    raw=$(proc_uptime "$pid")
    split_uptime "$raw"
  fi
  emit "gliff" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$active" "$total" "via SSH"
}

hypr_rdp_stats() {
  local raw active pid uid total t1 t2
  uid=$(id -u)
  raw=$(uptime_for_user omareach-hypr-rdp.service)
  split_uptime "$raw"
  if [[ -z "$UPTIME_ELAPSED" ]]; then
    raw=$(uptime_for_user hypr-rdp.service)
    split_uptime "$raw"
  fi
  active=$(active_conns_port 3389)
  t1=$(journal_count user omareach-hypr-rdp.service '(?i)(authenticated|client connected|session started)')
  t2=$(journal_count user hypr-rdp.service '(?i)(authenticated|client connected|session started)')
  total=$((t1 + t2))
  pid=$(pgrep -u "$uid" -x hypr-rdp 2>/dev/null | head -n1 || true)
  if [[ -z "$UPTIME_ELAPSED" && -n "$pid" ]]; then
    raw=$(proc_uptime "$pid")
    split_uptime "$raw"
  fi
  emit "hypr-rdp" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$active" "$total" "port 3389"
}

tunnel_stats() {
  local raw active total extra="" t1 t2
  raw=$(uptime_for_system cloudflared.service)
  split_uptime "$raw"
  if [[ -z "$UPTIME_ELAPSED" ]]; then
    raw=$(uptime_for_system newt.service)
    split_uptime "$raw"
  fi
  active="0"
  if pgrep -x cloudflared >/dev/null 2>&1; then
    active="1"; extra="cloudflared"
  elif pgrep -x newt >/dev/null 2>&1; then
    active="1"; extra="newt"
  fi
  t1=$(journal_count system cloudflared.service '(?i)(registered tunnel connection|connected)')
  t2=$(journal_count system newt.service '(?i)(connected|authenticated)')
  total=$((t1 + t2))
  emit "tunnel" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$active" "$total" "$extra"
}

printf '['
ssh_stats; printf ','
tailscale_stats; printf ','
vnc_stats; printf ','
rdp_stats; printf ','
rustdesk_stats; printf ','
sunshine_stats; printf ','
gliff_stats; printf ','
hypr_rdp_stats; printf ','
tunnel_stats
printf ']'
