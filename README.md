# OmaReach

[Português (Brasil)](README.pt-BR.md)

![OmaReach plugin preview](preview.png)

**OmaReach** is an Omarchy shell bar widget plugin for managing remote access services on your PC. It provides a quick dashboard, service controls, autostart configuration, and live logs for common remote access tools.

- **Plugin ID:** `omareach`
- **Kind:** `bar-widget`
- **Category:** Tools
- **Default section:** right
- **Author:** [fbnmtz](https://github.com/fbnmtz)

## Features

- **Dashboard tab**: summary of active services, collapsible service list, and per-service statistics.
- **Services tab**: install, start/stop toggle, autostart toggle, setup/config actions, remove/open actions where applicable.
- **Logs tab**: per-service log viewer (journalctl), color-highlighted important lines, and "Open full log" in an external floating terminal.
- **Auto refresh**: dashboard refreshes every 3s while open; otherwise every 60s.
- **Safe defaults**: VNC config defaults to localhost (`127.0.0.1:5900`) until you explicitly change it.
- **Omarchy-native actions**: uses Omarchy commands where available (`omarchy setup/remove security sshd`, `omarchy install service tailscale`, `omarchy pkg ...`).

## Supported Services

| Service | Backend | Status/Control | Notes |
|---|---|---:|---|
| SSH | `sshd.service` | Full | Setup/remove via Omarchy security commands |
| Tailscale | `tailscaled.service` | Full | Install via Omarchy, open admin, autostart toggle |
| VNC | `wayvnc` (user service/transient) | MVP+ | Wayland/Hyprland-friendly; config at `~/.config/wayvnc/config` |
| RDP | `xrdp` (AUR) | Experimental | Limited on Hyprland/Wayland; prefer VNC/RustDesk |
| RustDesk | `rustdesk` app/service | MVP | App-oriented start/stop; autostart best-effort |

## Requirements

- Omarchy with Quickshell-based shell and Hyprland.
- `bash`, `systemctl`, `journalctl`, `ss`, `pgrep`, `awk`, `sed`, `date`.
- Optional depending on service: `openssh`, `tailscale`, `wayvnc`, `xrdp` (AUR), `rustdesk`.
- Omarchy commands on `PATH`: `omarchy`, `omarchy-shell`, `omarchy-launch-floating-terminal-with-presentation`, `omarchy pkg`, `omarchy pkg aur`.

## Installation

### From a Git repository (recommended for marketplace/publication)

```bash
omarchy plugin add https://github.com/<owner>/<repo>.git --enable
```

Or manually:

```bash
git clone https://github.com/<owner>/<repo>.git ~/.config/omarchy/plugins/omareach
omarchy-shell shell rescanPlugins
omarchy plugin enable omareach --section right
```

Validate the plugin:

```bash
omarchy plugin validate ~/.config/omarchy/plugins/omareach
```

## Uninstall

Using Omarchy:

```bash
omarchy plugin remove omareach
```

Or disable it first, then remove:

```bash
omarchy plugin disable omareach
omarchy plugin remove omareach
```

Manual removal:

```bash
rm -rf ~/.config/omarchy/plugins/omareach
omarchy-shell shell reloadPlugins
```

> Optional cleanup: this plugin may create/use `~/.config/wayvnc/config` for VNC configuration. Remove it only if you no longer need it.

## Usage

- **Left click** bar icon: open/close popup.
- **Right click** bar icon: refresh status/stats.
- Add to bar manually if needed:

```bash
omarchy bar put omareach --section right
```

Reload after local changes:

```bash
omarchy-shell shell reloadPlugins
```

## Tabs

### Dashboard

- Collapsible **Active services** summary card.
- Per-service stats panel:
  - **Uptime**: elapsed time (e.g. `1h40m20s`); hover shows start date as `YYYY/MM/DD - HH:MM:SS`.
  - **Active connections**: best-effort (e.g. SSH port 22 established, Tailscale online peers).
  - **Total connections**: best-effort (e.g. SSH accepted entries from journal).
  - **Info**: port/IP/PID when available.
- Quick start/stop toggle (or Install when missing).

### Services

- Per-service controls:
  - **Start/Stop toggle** (ToggleSwitch).
  - **Autostart toggle** (enable/disable service autostart).
  - **Setup/Config**: service-specific configuration.
  - **Remove/Open**: where applicable.
- Notes/caveats shown inline (e.g. RDP limited on Hyprland/Wayland).

### Logs

- Per-service log selector.
- Last ~80 journal lines with color highlighting:
  - red: `error`, `failed`, `fatal`, `critical`
  - yellow: `warn`
  - green: `start`, `active`, `listening`, `connected`
  - neutral: other lines
- **Open full log** button opens the full service log in a floating terminal (`journalctl ... | less +G`).
- Log text is rendered as plain text for safety.

## Scripts

All helper scripts are in `scripts/`:

```text
scripts/
  check.sh               # service status JSON (installed/enabled/active)
  stats.sh               # service stats JSON (uptime/connections/info)
  ssh-install.sh
  ssh-setup.sh
  ssh-remove.sh
  tailscale-install.sh
  tailscale-config.sh
  vnc-install.sh
  vnc-config.sh          # creates/edits ~/.config/wayvnc/config
  rdp-install.sh         # installs xrdp from AUR
  rdp-config.sh
  rustdesk-install.sh
  rustdesk-config.sh
  README.md
```

## File Structure

```text
omareach/
  manifest.json
  BarWidget.qml
  README.md
  README.pt-BR.md
  i18n/
    en.json
    pt-BR.json
  scripts/
    ...
```

## Configuration Notes

### VNC (wayvnc)

- Config file: `~/.config/wayvnc/config`
- Default created by plugin/script:
  ```ini
  address=127.0.0.1
  port=5900
  enable_auth=false
  ```
- For remote access, change `address` to `0.0.0.0` or a Tailscale IP and configure authentication as needed.
- Prefer Tailscale/SSH tunnel for secure exposure.

### RDP (xrdp)

- `xrdp` is installed from AUR and is **experimental/limited on Hyprland/Wayland**.
- For graphical remote access on Wayland, prefer VNC (wayvnc) or RustDesk.

## Security & Permissions

- The plugin runs inside Omarchy shell (QML plugin context).
- Privileged actions use `pkexec` with a reason where appropriate.
- Log/command output is rendered as plain text.
- VNC defaults to localhost-only for safer initial setup.
- Review scripts before enabling on sensitive systems.

## Troubleshooting

- **Plugin not visible:** run `omarchy-shell shell reloadPlugins` and `omarchy bar put omareach --section right`.
- **No logs shown:** user may lack permission to read system journal entries; check `journalctl` permissions/groups.
- **xrdp install fails:** ensure AUR is accessible (`yay`/AUR helper configured) and use `omarchy pkg aur add xrdp`.
- **VNC not reachable remotely:** check `~/.config/wayvnc/config` bind address, firewall, and Tailscale/network route.

## Development

```bash
omarchy plugin validate ~/.config/omarchy/plugins/omareach
omarchy agent look plugin ~/.config/omarchy/plugins/omareach
omarchy-shell shell reloadPlugins
```

## License

Add a `LICENSE` file before publishing to the marketplace (MIT is a common choice for Omarchy plugins).
