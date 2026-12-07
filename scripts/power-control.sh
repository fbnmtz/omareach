#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/omareach"
paused_file="$state_dir/paused-services.json"
action="${1:-status}"
refuse_symlink "$state_dir" "$paused_file"

is_system_svc() {
  [[ "$1" == "ssh" || "$1" == "tailscale" || "$1" == "rdp" || "$1" == "tunnel" ]]
}

unit_for_sys() {
  case "$1" in
    ssh) printf 'sshd.service' ;;
    tailscale) printf 'tailscaled.service' ;;
    rdp) printf 'xrdp.service' ;;
    tunnel)
      if systemctl cat newt.service >/dev/null 2>&1 && ! systemctl cat cloudflared.service >/dev/null 2>&1; then
        printf 'newt.service'
      else
        printf 'cloudflared.service'
      fi
      ;;
  esac
}

run_batch_sys() {
  local act="$1"
  shift
  local units=("$@")
  (( ${#units[@]} == 0 )) && return 0
  local cmd=(systemctl "$act" "${units[@]}")
  local reason="OmaReach needs to $act ${units[*]}"
  if command -v omarchy-shell >/dev/null 2>&1; then
    omarchy-shell -q omarchy.polkit expect "${cmd[*]}" "$reason" || true
  fi
  pkexec "${cmd[@]}"
}

case "$action" in
  status)
    if [[ -f "$paused_file" ]]; then
      printf '{"paused":true,"services":%s}\n' "$(cat "$paused_file")"
    else
      printf '{"paused":false,"services":[]}\n'
    fi
    ;;
  off)
    install -d -m 700 "$state_dir"
    active_ids=()
    sys_units=()
    user_svcs=()
    status_json=$(bash "$SCRIPT_DIR/check.sh" 2>/dev/null || printf '[]')
    while IFS= read -r sid; do
      [[ -z "$sid" ]] && continue
      active_ids+=("$sid")
      if is_system_svc "$sid"; then
        sys_units+=("$(unit_for_sys "$sid")")
      else
        user_svcs+=("$sid")
      fi
    done < <(printf '%s' "$status_json" | jq -r '.[] | select(.active=="active") | .id' 2>/dev/null || true)

    paused_ids=()
    for usvc in "${user_svcs[@]}"; do
      if bash "$SCRIPT_DIR/service-control.sh" "$usvc" stop; then
        paused_ids+=("$usvc")
      fi
    done
    if (( ${#sys_units[@]} > 0 )); then
      if run_batch_sys stop "${sys_units[@]}"; then
        for sid in "${active_ids[@]}"; do
          is_system_svc "$sid" && paused_ids+=("$sid")
        done
      elif (( ${#paused_ids[@]} == 0 )); then
        exit 1
      fi
    fi

    (
      umask 077
      if (( ${#paused_ids[@]} == 0 )); then
        printf '[]\n' > "$paused_file"
      else
        printf '%s\n' "${paused_ids[@]}" | jq -R . | jq -s . > "$paused_file"
      fi
    )
    ;;
  on)
    if [[ ! -f "$paused_file" ]]; then
      exit 0
    fi
    paused_list=()
    sys_units=()
    user_svcs=()
    while IFS= read -r sid; do
      [[ -z "$sid" ]] && continue
      paused_list+=("$sid")
      if is_system_svc "$sid"; then
        sys_units+=("$(unit_for_sys "$sid")")
      else
        user_svcs+=("$sid")
      fi
    done < <(jq -r '.[]' "$paused_file" 2>/dev/null || true)

    for usvc in "${user_svcs[@]}"; do
      bash "$SCRIPT_DIR/service-control.sh" "$usvc" start || true
    done
    if (( ${#sys_units[@]} > 0 )); then
      run_batch_sys start "${sys_units[@]}" || true
    fi

    # Confirm each paused service is actually active before clearing its entry.
    status_json=$(bash "$SCRIPT_DIR/check.sh" 2>/dev/null || printf '[]')
    remaining_ids=()
    for sid in "${paused_list[@]}"; do
      is_act=$(printf '%s' "$status_json" | jq -r --arg id "$sid" '.[] | select(.id==$id) | .active' 2>/dev/null || true)
      if [[ "$is_act" != "active" ]]; then
        remaining_ids+=("$sid")
      fi
    done

    if (( ${#remaining_ids[@]} == 0 )); then
      rm -f "$paused_file"
    else
      (
        umask 077
        printf '%s\n' "${remaining_ids[@]}" | jq -R . | jq -s . > "$paused_file"
      )
      echo "Still paused (failed or denied): ${remaining_ids[*]}" >&2
      exit 1
    fi
    ;;
  *)
    echo "Usage: $0 <status|off|on>" >&2
    exit 1
    ;;
esac
