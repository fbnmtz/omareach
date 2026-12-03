#!/usr/bin/env bash
set -eu

json_escape() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }

fmt_elapsed() {
  local secs="$1"
  [[ "$secs" =~ ^[0-9]+$ ]] || { printf ''; return; }
  local h=$((secs/3600))
  local m=$(((secs%3600)/60))
  local s=$((secs%60))
  if (( h > 0 )); then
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
  ss -Htan state established "( sport = :$port or dport = :$port )" 2>/dev/null | wc -l | awk '{$1=$1;print}'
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
  active=$(ss -Htan state established '( sport = :22 or dport = :22 )' 2>/dev/null | wc -l | awk '{$1=$1;print}')
  total=$(journalctl -u sshd.service --no-pager --output=cat 2>/dev/null | grep -c 'Accepted ' || true)
  raw=$(uptime_for_system sshd.service)
  split_uptime "$raw"
  emit "ssh" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$active" "$total" "port 22"
}

tailscale_stats() {
  local raw peers extra
  raw=$(uptime_for_system tailscaled.service)
  split_uptime "$raw"
  peers="0"; extra=""
  if command -v tailscale >/dev/null 2>&1; then
    peers=$(tailscale status --json 2>/dev/null | jq -r '[.Peer // {} | to_entries[] | select(.value.Online==true)] | length' 2>/dev/null || echo "0")
    extra=$(tailscale ip -4 2>/dev/null | head -n1 | awk '{$1=$1;print}' || true)
  fi
  [[ -z "$peers" ]] && peers="0"
  emit "tailscale" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$peers" "-" "${extra:+ip $extra}"
}

vnc_stats() {
  local raw active pid
  raw=$(uptime_for_user fgm-remotely-wayvnc.service)
  split_uptime "$raw"
  if [[ -z "$UPTIME_ELAPSED" ]]; then
    raw=$(uptime_for_user wayvnc.service)
    split_uptime "$raw"
  fi
  active=$(active_conns_port 5900)
  pid=$(pgrep -x wayvnc | head -n1 || true)
  if [[ -z "$UPTIME_ELAPSED" && -n "$pid" ]]; then
    raw=$(proc_uptime "$pid")
    split_uptime "$raw"
  fi
  emit "wayvnc" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$active" "-" "port 5900"
}

rdp_stats() {
  local raw active
  raw=$(uptime_for_system xrdp.service)
  split_uptime "$raw"
  active=$(active_conns_port 3389)
  emit "rdp" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$active" "-" "port 3389"
}

rustdesk_stats() {
  local raw active pid
  raw=$(uptime_for_user rustdesk.service)
  split_uptime "$raw"
  if [[ -z "$UPTIME_ELAPSED" ]]; then
    raw=$(uptime_for_system rustdesk.service)
    split_uptime "$raw"
  fi
  pid=$(pgrep -x rustdesk | head -n1 || true)
  active="0"
  [[ -n "$pid" ]] && active="1"
  if [[ -z "$UPTIME_ELAPSED" && -n "$pid" ]]; then
    raw=$(proc_uptime "$pid")
    split_uptime "$raw"
  fi
  emit "rustdesk" "$UPTIME_ELAPSED" "$UPTIME_SINCE" "$active" "-" "${pid:+pid $pid}"
}

printf '['
ssh_stats; printf ','
tailscale_stats; printf ','
vnc_stats; printf ','
rdp_stats; printf ','
rustdesk_stats
printf ']'
