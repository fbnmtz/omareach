# Scripts Remotely

Scripts de instalação e configuração para cada serviço suportado pelo plugin.

## SSH
- `ssh-install.sh` - instala OpenSSH
- `ssh-setup.sh` - configura sshd via Omarchy
- `ssh-remove.sh` - remove/desabilita sshd via Omarchy

## Tailscale
- `tailscale-install.sh` - instala Tailscale via Omarchy
- `tailscale-config.sh` - abre admin do Tailscale / instruções de `tailscale up`

## VNC (wayvnc)
- `vnc-install.sh` - instala wayvnc
- `vnc-config.sh` - cria/edita `~/.config/wayvnc/config` (default localhost:5900)

## RDP (xrdp, experimental no Hyprland/Wayland)
- `rdp-install.sh` - instala xrdp via AUR (`omarchy pkg aur add xrdp`)
- `rdp-config.sh` - mostra caveat e abre `/etc/xrdp/xrdp.ini` se existir

## RustDesk
- `rustdesk-install.sh` - instala RustDesk
- `rustdesk-config.sh` - abre o RustDesk para configuração
