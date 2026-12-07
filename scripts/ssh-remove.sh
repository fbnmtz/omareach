#!/usr/bin/env bash
set -euo pipefail
# Remove/disable the SSH server via Omarchy.
exec omarchy remove security sshd "$@"
