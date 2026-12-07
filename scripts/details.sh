#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

service_id="${1:-ssh}"
range="${2:-12h}"
uid=$(id -u)

fmt_mem() {
  local bytes="${1:-}"
  [[ "$bytes" =~ ^[0-9]+$ ]] || { printf '-'; return; }
  if (( bytes >= 1073741824 )); then
    awk -v b="$bytes" 'BEGIN { printf "%.1f GB", b/1073741824 }'
  elif (( bytes >= 1048576 )); then
    awk -v b="$bytes" 'BEGIN { printf "%.1f MB", b/1048576 }'
  elif (( bytes >= 1024 )); then
    awk -v b="$bytes" 'BEGIN { printf "%.0f KB", b/1024 }'
  else
    printf '%s B' "$bytes"
  fi
}

fmt_cpu_ns() {
  local ns="${1:-}"
  [[ "$ns" =~ ^[0-9]+$ ]] || { printf '-'; return; }
  local ms=$((ns / 1000000))
  if (( ms >= 60000 )); then
    printf '%dm%ds' $((ms / 60000)) $(((ms % 60000) / 1000))
  elif (( ms >= 1000 )); then
    awk -v m="$ms" 'BEGIN { printf "%.1fs", m/1000 }'
  else
    printf '%dms' "$ms"
  fi
}

unit_resources() {
  local scope="$1" unit="$2" pid="" mem="-" cpu="-" raw_mem="" raw_cpu=""
  if [[ "$scope" == "user" ]]; then
    pid=$(systemctl --user show "$unit" -p MainPID --value 2>/dev/null || true)
    raw_mem=$(systemctl --user show "$unit" -p MemoryCurrent --value 2>/dev/null || true)
    raw_cpu=$(systemctl --user show "$unit" -p CPUUsageNSec --value 2>/dev/null || true)
  else
    pid=$(systemctl show "$unit" -p MainPID --value 2>/dev/null || true)
    raw_mem=$(systemctl show "$unit" -p MemoryCurrent --value 2>/dev/null || true)
    raw_cpu=$(systemctl show "$unit" -p CPUUsageNSec --value 2>/dev/null || true)
  fi
  [[ -z "$pid" || "$pid" == "0" ]] && pid="-"
  [[ "$raw_mem" =~ ^[0-9]+$ ]] && mem=$(fmt_mem "$raw_mem")
  [[ "$raw_cpu" =~ ^[0-9]+$ ]] && cpu=$(fmt_cpu_ns "$raw_cpu")
  printf '%s\t%s\t%s' "$pid" "$mem" "$cpu"
}

proc_resources() {
  local proc_name="$1" pid="" kb="" mem="-" cpu="-"
  pid=$(pgrep -u "$uid" -x "$proc_name" 2>/dev/null | head -n1 || true)
  if [[ -n "$pid" ]]; then
    kb=$(ps -p "$pid" -o rss= 2>/dev/null | tr -d ' ' || true)
    [[ "$kb" =~ ^[0-9]+$ ]] && mem=$(fmt_mem $((kb * 1024)))
    cpu=$(ps -p "$pid" -o time= 2>/dev/null | tr -d ' ' || true)
    [[ -z "$cpu" ]] && cpu="-"
  else
    pid="-"
  fi
  printf '%s\t%s\t%s' "$pid" "$mem" "$cpu"
}

# Build an N-element JSON array of login counts over the requested range [oldest .. current].
hourly_histogram() {
  local scope="$1" unit="$2" pattern="$3" rng="$4"
  local bucket_secs=3600 num_buckets=12
  case "$rng" in
    1h)  bucket_secs=300;     num_buckets=12 ;;
    6h)  bucket_secs=1800;    num_buckets=12 ;;
    12h) bucket_secs=3600;    num_buckets=12 ;;
    24h) bucket_secs=7200;    num_buckets=12 ;;
    7d)  bucket_secs=43200;   num_buckets=14 ;;
    30d) bucket_secs=172800;  num_buckets=15 ;;
    6m)  bucket_secs=1296000; num_buckets=12 ;;
    1y)  bucket_secs=2628000; num_buckets=12 ;;
    *)   bucket_secs=3600;    num_buckets=12 ;;
  esac
  local now_epoch start_epoch ts_list="" since_str
  now_epoch=$(date +%s)
  local cur_bucket_end=$(( ((now_epoch / bucket_secs) + 1) * bucket_secs ))
  start_epoch=$(( cur_bucket_end - num_buckets * bucket_secs ))
  since_str=$(date -d "@$start_epoch" '+%Y-%m-%d %H:%M:%S')
  if [[ "$scope" == "user" ]]; then
    ts_list=$(journalctl --user -u "$unit" --since "$since_str" --no-pager --output=short-unix -g "$pattern" 2>/dev/null || true)
  else
    ts_list=$(journalctl -u "$unit" --since "$since_str" --no-pager --output=short-unix -g "$pattern" 2>/dev/null || true)
  fi
  awk -v base="$start_epoch" -v bsec="$bucket_secs" -v nb="$num_buckets" '
    BEGIN { for (i = 0; i < nb; i++) b[i] = 0 }
    /^[0-9]+/ {
      t = int($1)
      idx = int((t - base) / bsec)
      if (idx >= 0 && idx < nb) b[idx]++
    }
    END {
      printf "["
      for (i = 0; i < nb; i++) {
        if (i > 0) printf ","
        printf "%d", b[i]
      }
      printf "]"
    }
  ' <<< "$ts_list"
}

port_listen_addr() {
  local port="$1"
  ss -Htlpn "sport = :$port" 2>/dev/null | awk '{print $4}' | head -n1 || true
}

port_peers_json() {
  local port="$1"
  local peers
  peers=$(ss -Htan state established "( sport = :$port or dport = :$port )" 2>/dev/null | awk '{print $5}' || true)
  if [[ -z "$peers" ]]; then
    printf '[]'
    return
  fi
  printf '%s\n' "$peers" | jq -R . | jq -s .
}

kv() {
  printf '{"label":"%s","value":"%s"}' "$(json_escape "$1")" "$(json_escape "$2")"
}

pid="" mem="-" cpu="-" active="0" logins="0" failed="0" listen="-" port="-"
histogram='[0,0,0,0,0,0,0,0,0,0,0,0]'
peers_json='[]'
details_json='[]'

case "$service_id" in
  ssh)
    port="22"
    IFS=$'\t' read -r pid mem cpu <<< "$(unit_resources system sshd.service)"
    active=$({ ss -Htan state established '( sport = :22 or dport = :22 )' 2>/dev/null | wc -l | tr -d ' '; } || true)
    [[ -z "$active" ]] && active="0"
    logins=$(journal_count system sshd.service 'Accepted ')
    failed=$(journal_count system sshd.service '(?i)(failed password|invalid user|authentication failure|connection closed by authenticating)')
    histogram=$(hourly_histogram system sshd.service 'Accepted ' "$range")
    listen=$(port_listen_addr 22)
    [[ -z "$listen" ]] && listen="-"
    peers_json=$(port_peers_json 22)
    last_login=$(journalctl -u sshd.service -n 1 --no-pager --output=short --no-hostname -g 'Accepted ' 2>/dev/null | cut -c1-15 || true)
    [[ -z "$last_login" ]] && last_login="-"
    details_json="[$(kv "Unit" "sshd.service"),$(kv "Listen" "$listen"),$(kv "Port" "22"),$(kv "Last login" "$last_login")]"
    ;;
  tailscale)
    port="41641"
    IFS=$'\t' read -r pid mem cpu <<< "$(unit_resources system tailscaled.service)"
    logins=$(journal_count system tailscaled.service 'audit: SSH login:')
    failed=$(journal_count system tailscaled.service '(?i)(access denied|auth failed|login failed|ssh-session.*(denied|failed|error))')
    histogram=$(hourly_histogram system tailscaled.service 'audit: SSH login:' "$range")
    ts_state="-" ts_ip="-" ts_net="-" ts_host="-" ts_online="0"
    if command -v tailscale >/dev/null 2>&1; then
      ts_json=$(tailscale status --json 2>/dev/null || true)
      if [[ -n "$ts_json" ]]; then
        ts_state=$(printf '%s' "$ts_json" | jq -r '.BackendState // "-"' 2>/dev/null || echo "-")
        ts_ip=$(printf '%s' "$ts_json" | jq -r '.TailscaleIPs[0] // "-"' 2>/dev/null || echo "-")
        ts_net=$(printf '%s' "$ts_json" | jq -r '.CurrentTailnet.Name // "-"' 2>/dev/null || echo "-")
        ts_host=$(printf '%s' "$ts_json" | jq -r '.Self.HostName // "-"' 2>/dev/null || echo "-")
        ts_online=$(printf '%s' "$ts_json" | jq -r '[.Peer // {} | to_entries[] | select(.value.Online==true)] | length' 2>/dev/null || echo "0")
        active=$(printf '%s' "$ts_json" | jq -r '[.Peer // {} | to_entries[] | select(.value.Active==true)] | length' 2>/dev/null || echo "0")
        peers_json=$(printf '%s' "$ts_json" | jq -c '[.Peer // {} | to_entries[] | select(.value.Active==true) | "\(.value.HostName) (\(.value.TailscaleIPs[0] // ""))"]' 2>/dev/null || echo '[]')
      fi
    fi
    listen="$ts_ip"
    details_json="[$(kv "State" "$ts_state"),$(kv "Tailnet" "$ts_net"),$(kv "Hostname" "$ts_host"),$(kv "Online peers" "$ts_online")]"
    ;;
  wayvnc)
    port="5900"
    IFS=$'\t' read -r pid mem cpu <<< "$(unit_resources user omareach-wayvnc.service)"
    [[ "$pid" == "-" ]] && IFS=$'\t' read -r pid mem cpu <<< "$(proc_resources wayvnc)"
    active=$({ ss -Htan state established '( sport = :5900 or dport = :5900 )' 2>/dev/null | wc -l | tr -d ' '; } || true)
    [[ -z "$active" ]] && active="0"
    logins=$(journal_count user omareach-wayvnc.service '(?i)(new connection|new client connected|client connected|authenticated)')
    failed=$(journal_count user omareach-wayvnc.service '(?i)(failed|error|rejected)')
    histogram=$(hourly_histogram user omareach-wayvnc.service '(?i)(new connection|new client connected|client connected|authenticated)' "$range")
    listen=$(port_listen_addr 5900)
    [[ -z "$listen" ]] && listen="-"
    peers_json=$(port_peers_json 5900)
    auth_cfg="-"
    if [[ -f "$HOME/.config/wayvnc/config" ]]; then
      auth_cfg=$(grep -E '^[[:space:]]*enable_auth=' "$HOME/.config/wayvnc/config" | tail -n1 | cut -d= -f2- || echo "-")
      [[ -z "$auth_cfg" ]] && auth_cfg="-"
    fi
    details_json="[$(kv "Unit" "omareach-wayvnc"),$(kv "Listen" "$listen"),$(kv "Port" "5900"),$(kv "Auth enabled" "$auth_cfg")]"
    ;;
  rdp)
    port="3389"
    IFS=$'\t' read -r pid mem cpu <<< "$(unit_resources system xrdp.service)"
    active=$({ ss -Htan state established '( sport = :3389 or dport = :3389 )' 2>/dev/null | wc -l | tr -d ' '; } || true)
    [[ -z "$active" ]] && active="0"
    logins=$(journal_count system xrdp.service '(?i)(login successful|authenticated)')
    failed=$(journal_count system xrdp.service '(?i)(login failed|error|denied)')
    histogram=$(hourly_histogram system xrdp.service '(?i)(login successful|authenticated)' "$range")
    listen=$(port_listen_addr 3389)
    [[ -z "$listen" ]] && listen="-"
    peers_json=$(port_peers_json 3389)
    details_json="[$(kv "Unit" "xrdp.service"),$(kv "Listen" "$listen"),$(kv "Port" "3389"),$(kv "Backend" "X11 (experimental)")]"
    ;;
  rustdesk)
    port="-"
    IFS=$'\t' read -r pid mem cpu <<< "$(proc_resources rustdesk)"
    [[ -n "$pid" && "$pid" != "-" ]] && active="1" || active="0"
    logins=$(journal_count user rustdesk.service '(?i)(logged in|client connected|authenticated)')
    failed=$(journal_count user rustdesk.service '(?i)(failed|error|denied)')
    histogram=$(hourly_histogram user rustdesk.service '(?i)(logged in|client connected|authenticated)' "$range")
    details_json="[$(kv "Process" "rustdesk"),$(kv "PID" "${pid:--}"),$(kv "Memory" "$mem"),$(kv "CPU time" "$cpu")]"
    ;;
  sunshine)
    port="47990"
    IFS=$'\t' read -r pid mem cpu <<< "$(unit_resources user omareach-sunshine.service)"
    [[ "$pid" == "-" ]] && IFS=$'\t' read -r pid mem cpu <<< "$(proc_resources sunshine)"
    active=$({ ss -Htan state established '( sport = :47989 or dport = :47989 )' 2>/dev/null | wc -l | tr -d ' '; } || true)
    [[ -z "$active" ]] && active="0"
    logins=$(journal_count user omareach-sunshine.service '(?i)(client connected|authenticated|stream started)')
    failed=$(journal_count user omareach-sunshine.service '(?i)(failed|error|rejected)')
    histogram=$(hourly_histogram user omareach-sunshine.service '(?i)(client connected|authenticated|stream started)' "$range")
    listen=$(port_listen_addr 47990)
    [[ -z "$listen" ]] && listen="-"
    peers_json=$(port_peers_json 47989)
    details_json="[$(kv "Unit" "omareach-sunshine"),$(kv "Web UI" "https://localhost:47990"),$(kv "Listen" "$listen"),$(kv "Stream port" "47989")]"
    ;;
  gliff)
    port="22"
    IFS=$'\t' read -r pid mem cpu <<< "$(proc_resources gliff-server)"
    [[ "$pid" == "-" ]] && IFS=$'\t' read -r pid mem cpu <<< "$(proc_resources gliff)"
    active=$(pgrep -u "$uid" -x gliff-server 2>/dev/null | wc -l | tr -d ' ' || echo "0")
    [[ "$active" =~ ^[0-9]+$ ]] || active="0"
    logins=$(journal_count system sshd.service 'gliff-server')
    failed=$(journal_count system sshd.service '(?i)(failed password|invalid user|authentication failure)')
    histogram=$(hourly_histogram system sshd.service 'gliff-server' "$range")
    listen=$(port_listen_addr 22)
    [[ -z "$listen" ]] && listen="-"
    peers_json=$(port_peers_json 22)
    details_json="[$(kv "Transport" "SSH (sshd)"),$(kv "Pipeline" "GPU H.264"),$(kv "Listen" "$listen"),$(kv "PID" "$pid")]"
    ;;
  hypr-rdp)
    port="3389"
    IFS=$'\t' read -r pid mem cpu <<< "$(unit_resources user omareach-hypr-rdp.service)"
    [[ "$pid" == "-" ]] && IFS=$'\t' read -r pid mem cpu <<< "$(proc_resources hypr-rdp)"
    active=$({ ss -Htan state established '( sport = :3389 or dport = :3389 )' 2>/dev/null | wc -l | tr -d ' '; } || true)
    [[ -z "$active" ]] && active="0"
    logins=$(journal_count user omareach-hypr-rdp.service '(?i)(authenticated|client connected|session started)')
    failed=$(journal_count user omareach-hypr-rdp.service '(?i)(failed|error|denied)')
    histogram=$(hourly_histogram user omareach-hypr-rdp.service '(?i)(authenticated|client connected|session started)' "$range")
    listen=$(port_listen_addr 3389)
    [[ -z "$listen" ]] && listen="-"
    peers_json=$(port_peers_json 3389)
    details_json="[$(kv "Unit" "omareach-hypr-rdp"),$(kv "Listen" "$listen"),$(kv "Port" "3389"),$(kv "Backend" "Hyprland/Wayland")]"
    ;;
  tunnel)
    port="-"
    IFS=$'\t' read -r pid mem cpu <<< "$(unit_resources system cloudflared.service)"
    [[ "$pid" == "-" ]] && IFS=$'\t' read -r pid mem cpu <<< "$(unit_resources system newt.service)"
    [[ "$pid" == "-" ]] && IFS=$'\t' read -r pid mem cpu <<< "$(proc_resources cloudflared)"
    [[ "$pid" == "-" ]] && IFS=$'\t' read -r pid mem cpu <<< "$(proc_resources newt)"
    [[ -n "$pid" && "$pid" != "-" ]] && active="1" || active="0"
    logins=$(journal_count system cloudflared.service '(?i)(registered tunnel connection|connected)')
    failed=$(journal_count system cloudflared.service '(?i)(error|failed|disconnect)')
    histogram=$(hourly_histogram system cloudflared.service '(?i)(registered tunnel connection|connected)' "$range")
    t_bin="none"
    command -v cloudflared >/dev/null 2>&1 && t_bin="cloudflared"
    command -v newt >/dev/null 2>&1 && t_bin="${t_bin/none/newt}"
    details_json="[$(kv "Client" "$t_bin"),$(kv "Unit" "cloudflared / newt"),$(kv "PID" "$pid"),$(kv "Memory" "$mem")]"
    ;;
  *)
    echo "Unknown service: $service_id" >&2
    exit 1
    ;;
esac

printf '{"id":"%s","pid":"%s","memory":"%s","cpu":"%s","active":"%s","logins":%s,"failed":%s,"listen":"%s","port":"%s","histogram":%s,"peers":%s,"details":%s}' \
  "$(json_escape "$service_id")" "$(json_escape "$pid")" "$(json_escape "$mem")" "$(json_escape "$cpu")" \
  "$(json_escape "$active")" "$logins" "$failed" "$(json_escape "$listen")" "$(json_escape "$port")" \
  "$histogram" "$peers_json" "$details_json"
