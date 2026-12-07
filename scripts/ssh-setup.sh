#!/usr/bin/env bash
set -euo pipefail
# Configure the SSH server via Omarchy (firewall, service, keys).
exec omarchy setup security sshd "$@"
