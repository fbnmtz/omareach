# OmaReach Scripts

Status, statistics, installation, and configuration scripts for each service supported by the plugin.

## Core Monitoring & Control
- `check.sh` - checks installation, enabled, and active status for all supported services (outputs JSON)
- `stats.sh` - gathers uptime, active connections, and log-based login counts (outputs JSON; RustDesk `activeConnections` reflects process presence `0`/`1`)
- `details.sh` - gathers per-service resource usage, 12-hour login histogram, failed attempts, active peers, and service details for Dashboard v2 (outputs JSON)
- `logs.sh` - fetches recent `journalctl` log lines for a service
- `logs-full.sh` - opens full service logs in `less +G`
- `service-control.sh` - starts, stops, enables, disables, or migrates supported services (`wayvnc migrate` upgrades legacy user units with `ExecStartPre`)
- `lib/common.sh` - shared helper functions (e.g., `json_escape`)

## SSH
- `ssh-install.sh` - installs OpenSSH
- `ssh-setup.sh` - configures `sshd` via Omarchy
- `ssh-remove.sh` - removes/disables `sshd` via Omarchy

## Tailscale
- `tailscale-install.sh` - installs Tailscale via Omarchy
- `tailscale-config.sh` - opens the Tailscale admin console and prints `tailscale up` instructions

## VNC (wayvnc)
- `vnc-install.sh` - installs `wayvnc`
- `vnc-config.sh` - creates/edits `~/.config/wayvnc/config` (default `127.0.0.1:5900` with `enable_auth=true`) and validates remote listeners
- `wayvnc-preflight.sh` - systemd `ExecStartPre` preflight validating `~/.config/wayvnc/config` before WayVNC starts or restarts

## RDP (xrdp, experimental on Hyprland/Wayland)
- `rdp-install.sh` - installs `xrdp` via AUR (`omarchy pkg aur add xrdp`)
- `rdp-config.sh` - prints Wayland caveat and opens `/etc/xrdp/xrdp.ini` if present

## RustDesk
- `rustdesk-install.sh` - installs RustDesk
- `rustdesk-config.sh` - launches RustDesk for configuration

## Sunshine (+ Moonlight)
- `sunshine-config.sh` - opens Sunshine Web UI (`https://localhost:47990`) and prints `ufw` port notes

## Gliff (Hyprland over SSH)
- `gliff-config.sh` - runs `gliff-probe` and prints SSH/Gliff usage (pass `--open` to launch `gliff`)

## hypr-rdp (Wayland RDP)
- `hypr-rdp-install.sh` - installs `hypr-rdp` via AUR
- `hypr-rdp-config.sh` - creates/edits `~/.config/hypr-rdp/config.toml` and prints `ufw` notes

## Tunnel (Cloudflare / Pangolin)
- `tunnel-install.sh` - installs `cloudflared` via Omarchy
- `tunnel-config.sh` - prints Cloudflare Tunnel (`cloudflared`) and Pangolin (`newt`) setup steps
