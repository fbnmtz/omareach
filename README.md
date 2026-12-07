# OmaReach

[Português (Brasil)](README.pt-BR.md)

[![GitHub Stars](https://img.shields.io/github/stars/fbnmtz/omareach?style=flat-square&logo=github&color=f5c400)](https://github.com/fbnmtz/omareach/stargazers)
[![License: MIT](https://img.shields.io/github/license/fbnmtz/omareach?style=flat-square&color=2ea44f)](LICENSE)
[![Version](https://img.shields.io/badge/version-0.2.0-blue?style=flat-square)](manifest.json)
[![Omarchy](https://img.shields.io/badge/Omarchy-4.5%20%2F%204.6%2B%20(Qt%206.12)-f5c400?style=flat-square)](https://omarchy.org)
[![Last Commit](https://img.shields.io/github/last-commit/fbnmtz/omareach?style=flat-square)](https://github.com/fbnmtz/omareach/commits/main)

![OmaReach — dashboard, services, and live logs](preview.png)

**OmaReach** is an Omarchy shell bar widget and background service plugin for remote access management. It provides a unified per-service dashboard with live KPIs, clickable time-range activity histograms, a session health gauge, a master pause/restore toggle, service/autostart controls, and a filterable `journalctl` log viewer for **SSH**, **Tailscale**, **VNC (`wayvnc`)**, **RDP (`xrdp`)**, and **RustDesk**.

- **Plugin ID:** `omareach` (`0.2.0`)
- **Kinds:** `bar-widget` and `service`
- **Category:** Tools (`right` bar section)
- **Author:** [fbnmtz](https://github.com/fbnmtz)
- **State & config:**
  - Master pause state (tracks services paused by the header toggle): `$XDG_STATE_HOME/omarchy/omareach/paused-services.json` (defaults to `~/.local/state/omarchy/omareach/paused-services.json`)
  - WayVNC configuration: `~/.config/wayvnc/config` (`0700` dir, `0600` file)
  - User systemd unit (when autostart enabled): `~/.config/systemd/user/omareach-wayvnc.service`

## Supported Services

| Service | Backend | Control | Notes |
| --- | --- | --- | --- |
| **SSH** | `sshd.service` | Full | Setup/remove via `omarchy setup/remove security sshd`; counts `Accepted` logins from journal |
| **Tailscale** | `tailscaled.service` | Full | Install via Omarchy; detects `BackendState`, active WireGuard peers (`Active == true`), and `audit: SSH login:` counts |
| **VNC** | `wayvnc` (user service/transient) | Full | Launches with `-v` for connection logging (`New connection`); safe `127.0.0.1:5900` + `enable_auth=true` default |
| **RDP** | `xrdp.service` (AUR) | Experimental | Limited on Hyprland/Wayland; prefer VNC (`wayvnc`), `hypr-rdp`, or RustDesk |
| **RustDesk** | `rustdesk` app/service | MVP | App-oriented start/stop (`setsid -f`); best-effort autostart |
| **Sunshine** | `sunshine` (user service/transient) | Full | Low-latency GPU streaming for Moonlight (`47989`/`47990`) |
| **Gliff** | `gliff` / `gliff-server` over SSH | Full | Omarchy-native Hyprland desktop over SSH with GPU H.264; reuses `sshd` |
| **hypr-rdp** | `hypr-rdp` (AUR, user service) | Full | Native Rust RDP server for Hyprland/Wayland (`3389`) |
| **Tunnel** | `cloudflared` / `newt` (Pangolin) | Full | Zero-port-forward tunnel access complementing Tailscale |

## Requirements

- Omarchy **4.5 / 4.6+ (Qt 6.12)** with the Quickshell-based Quattro shell (`omarchy-shell`) and Hyprland.
- Base system tools: `bash`, `systemctl`, `journalctl`, `ss`, `pgrep`, `jq`, `awk`, `sed`, `date`, `wl-copy`.
- Optional per-service packages: `openssh`, `tailscale`, `wayvnc`, `xrdp` (AUR), `rustdesk`.
- Omarchy CLI helpers on `PATH`: `omarchy`, `omarchy-shell`, `omarchy-launch-floating-terminal-with-presentation`.

## Install

From the public Git repository:

```bash
omarchy plugin add https://github.com/fbnmtz/omareach.git --enable
```

Or manually:

```bash
git clone https://github.com/fbnmtz/omareach.git ~/.config/omarchy/plugins/omareach
omarchy-shell shell rescanPlugins
omarchy plugin enable omareach --section right
```

Validate the plugin folder at any time:

```bash
omarchy plugin validate ~/.config/omarchy/plugins/omareach
```

## Structure

- [`manifest.json`](manifest.json) — plugin metadata and entry points (`BarWidget.qml`, `Service.qml`)
- [`BarWidget.qml`](BarWidget.qml) — bar icon button, `OmaReach` popup hero with icon-only header actions (`Logs`, `Services`, `Refresh`) and master `ToggleSwitch`, plus view routing (zero inline shell scripts)
- [`Service.qml`](Service.qml) — background service coordinating master pause/restore and per-service execution
- `views/` — modular QML views:
  - [`views/DashboardView.qml`](views/DashboardView.qml) — main dashboard with collapsible **Active services**, per-service subtabs, KPI cards, 12h/multi-range bar chart, session health gauge, service details, and active peers
  - [`views/ServicesView.qml`](views/ServicesView.qml) — per-service autostart, start/stop/install, setup, remove, and open controls
  - [`views/LogsView.qml`](views/LogsView.qml) — service log selector, severity/login filters, `Copy`/`Refresh`/`Full log`, and auto-scrolling log viewer
  - [`views/DashboardOldView.qml`](views/DashboardOldView.qml) — legacy v1 dashboard view (disabled)
- `i18n/` — localization files ([`en.json`](i18n/en.json), [`pt-BR.json`](i18n/pt-BR.json))
- `scripts/` — all system inspection, service control, and log helpers:
  - [`scripts/check.sh`](scripts/check.sh) — JSON service status (`installed`, `enabled`, `active`)
  - [`scripts/stats.sh`](scripts/stats.sh) — JSON metrics (`uptime` with `d`/`mo`/`y` rollover, active connections, and current-boot log-based login counts)
  - [`scripts/details.sh`](scripts/details.sh) — per-service PID, RSS memory, CPU time, configurable-range login histogram (`1h`–`1y`), failed attempts, active peers, and metadata
  - [`scripts/power-control.sh`](scripts/power-control.sh) — master pause/restore (`off` saves active services and stops them; `on` restores only previously active services)
  - [`scripts/service-control.sh`](scripts/service-control.sh) — `start` / `stop` / `enable` / `disable` dispatcher with `omarchy.polkit` + `pkexec` support
  - [`scripts/logs.sh`](scripts/logs.sh) / [`scripts/logs-full.sh`](scripts/logs-full.sh) — recent `journalctl` viewer and full `less +G` log launcher
  - [`scripts/lib/common.sh`](scripts/lib/common.sh) — shared RFC 8259 `json_escape` helper
  - Service setup helpers: `ssh-*.sh`, `tailscale-*.sh`, `vnc-*.sh`, `rdp-*.sh`, `rustdesk-*.sh`

## Views & Features

### Header Controls
- **Logs (`󰌱`):** opens the **Logs** view (`← Back` returns to the dashboard).
- **Services (`󰒓`):** opens the **Services** configuration view (`← Back` returns to the dashboard).
- **Refresh (`󰑐`):** refreshes status, stats, and the active view immediately.
- **Master Toggle:** disabling pauses all currently active services and records them in `paused-services.json`; re-enabling restores only the services that were active before pausing.

### Main Dashboard (`views/DashboardView.qml`)
- Collapsible **Active services** summary card with progress bar.
- Per-service subtabs (**SSH**, **Tailscale**, **VNC**, **RDP**, **RustDesk**) with status dot, uptime (`d`/`mo`/`y` rollover), `Setup`, and `Start/Stop` or `Install`.
- **4 KPI Cards:** `Active` connections/tunnels, `Logins (boot)`, `Failed / Errors`, and `Memory / CPU`.
- **Login Activity Chart:** `Canvas` bar chart; click the card to cycle time ranges (`1h` → `6h` → `12h` → `24h` → `7d` → `30d` → `6m` → `1y`).
- **Session Breakdown Gauge:** `Canvas` arc gauge showing login success rate (`%`) alongside `Logins` and `Failed/Err` counts.
- **Service Details & Active Peers:** 2-column metadata grid (`Unit`, `Listen`, `Port`, `Auth enabled`, `Tailnet`, etc.) and live connected peers/sockets.

### Services (`views/ServicesView.qml`)
- Per-service **Autostart** toggle, **Start/Stop** toggle (or **Install**), **Setup**, **Remove**, and **Open** buttons with Wayland/X11 notes.

### Logs (`views/LogsView.qml`)
- Service selector pills and filter pills: **All**, **Errors**, **Warnings**, and **Logins** (highlighting successful logins in green, warnings in yellow, errors in red), plus live line count.
- **Copy** (`wl-copy`), **Refresh**, and **Full log** (`journalctl ... | less +G` in a floating terminal), auto-scrolling to the latest entries.

## Configuration & Security

- **No inline shell code in QML:** all subprocess execution is isolated in `scripts/`.
- **Safe VNC defaults:** `vnc-config.sh` creates `~/.config/wayvnc/config` with `0700`/`0600` permissions, `address=127.0.0.1:5900`, and `enable_auth=true`. For remote access over Tailscale or LAN, set `address=<tailscale-ip>` (or `0.0.0.0`), configure `username` and `password`, and allow port `5900/tcp` in `ufw`:
  ```bash
  sudo ufw allow in on tailscale0 to any port 5900 proto tcp
  ```
- **Privileged actions:** system unit changes (`sshd`, `tailscaled`, `xrdp`) prompt via `omarchy.polkit` and `pkexec`.
- **Plain-text rendering:** all log lines and command outputs render with `Text.PlainText`.

## Validate

```bash
omarchy plugin validate ~/.config/omarchy/plugins/omareach
for f in scripts/*.sh scripts/lib/*.sh; do bash -n "$f"; done
```

## Remove

```bash
omarchy plugin disable omareach
omarchy plugin remove omareach
```

## Origin, credits & license

MIT licensed — see [`LICENSE`](LICENSE).

- `omareach` by [fbnmtz](https://github.com/fbnmtz)
- Built for the [Omarchy](https://omarchy.org) shell (Quickshell/QML)
