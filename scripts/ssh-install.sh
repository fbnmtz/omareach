#!/usr/bin/env bash
set -euo pipefail
# Instala OpenSSH (se necessário) para acesso remoto via SSH.
omarchy pkg add openssh
echo
echo "OpenSSH instalado. Execute ssh-setup.sh para configurar o sshd."
