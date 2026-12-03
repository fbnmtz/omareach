#!/usr/bin/env bash
set -euo pipefail
# Remove/desabilita o servidor SSH via Omarchy.
exec omarchy remove security sshd "$@"
