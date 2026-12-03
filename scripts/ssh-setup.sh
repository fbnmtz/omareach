#!/usr/bin/env bash
set -euo pipefail
# Configura o servidor SSH via Omarchy (firewall, serviço, chaves).
exec omarchy setup security sshd "$@"
