#!/usr/bin/env bash
# Shared helper functions for OmaReach scripts.

# Escape backslashes, double quotes, and control characters for JSON string literals.
json_escape() {
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "${1-}" | jq -Rsa . | sed 's/^"//; s/"$//'
    return
  fi
  local s="${1-}"
  s=${s//\\/\\\\}
  s=${s//\"/\\\"}
  s=${s//$'\n'/\\n}
  s=${s//$'\r'/\\r}
  s=${s//$'\t'/\\t}
  printf '%s' "$s"
}

# Count matching current-boot journal entries for a systemd unit.
journal_count() {
  local scope="$1" unit="$2" pattern="$3" count=""
  if [[ "$scope" == "user" ]]; then
    count=$({ journalctl --user -u "$unit" -b --no-pager --output=cat -g "$pattern" 2>/dev/null | wc -l | tr -d ' '; } || true)
  else
    count=$({ journalctl -u "$unit" -b --no-pager --output=cat -g "$pattern" 2>/dev/null | wc -l | tr -d ' '; } || true)
  fi
  [[ "$count" =~ ^[0-9]+$ ]] || count="0"
  printf '%s' "$count"
}
