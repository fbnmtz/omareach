#!/usr/bin/env bash
set -euo pipefail
# Install OpenSSH (if needed) for remote SSH access.
omarchy pkg add openssh
echo
echo "OpenSSH installed. Run ssh-setup.sh to configure sshd."
