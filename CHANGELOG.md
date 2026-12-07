# Changelog

All notable changes to **OmaReach** are documented in this file.

## [0.2.5] - 2026-12-07

### Security & Fixed
- **Verified legacy unit migration & symlink protection (`scripts/service-control.sh`, `scripts/lib/common.sh`, `scripts/vnc-config.sh`, `scripts/hypr-rdp-config.sh`, `scripts/power-control.sh`):** Added `is_verified_legacy_wayvnc_unit()` so migration only rewrites untouched `v0.1.0`/`v0.2.2` templates while preserving custom user units, and added `refuse_symlink()` to reject symlink destinations across all config, state, and systemd unit paths (omacom/omarchy-plugin-marketplace#17350).

## [0.2.4] - 2026-12-07

### Fixed
- **Legacy WayVNC unit migration (`scripts/service-control.sh`, `Service.qml`, `README.md`):** Added `service-control.sh wayvnc migrate` and automatic `Service.qml` startup migration to upgrade existing `omareach-wayvnc.service` units with `ExecStartPre` (`wayvnc-preflight.sh`), plus documented the upgrade steps in `README.md` (omacom/omarchy-plugin-marketplace#17350).

## [0.2.3] - 2026-12-07

### Security & Fixed
- **WayVNC autostart preflight (`scripts/wayvnc-preflight.sh`, `scripts/service-control.sh`):** Added `ExecStartPre` preflight to `omareach-wayvnc.service` so login autostart and `Restart=on-failure` enforce `validate_wayvnc_config()` before launching `wayvnc` (omacom/omarchy-plugin-marketplace#17350).
- **Active Tailscale interface & TLS verification (`scripts/lib/common.sh`):** Updated `validate_wayvnc_config()` with `is_active_tailscale_ip()` to verify `tailscale status --json` (`BackendState == "Running"`), `.TailscaleIPs`, and `ip -o addr show dev tailscale* up` assignment, plus `-r` readability checks for TLS certificate/key files.

## [0.2.2] - 2026-12-07

### Security & Fixed
- **WayVNC remote listener validation (`scripts/lib/common.sh`, `scripts/vnc-config.sh`, `scripts/service-control.sh`):** Added `validate_wayvnc_config()` to refuse non-loopback WayVNC listeners unless `enable_auth=true` (with credentials or `enable_pam=true`) and a protected transport (Tailscale IP or TLS `certificate_file`/`private_key_file`) are configured; `vnc-config.sh` rolls back invalid edits to the last safe configuration without restarting the server (omacom/omarchy-plugin-marketplace#17350).
- **Resume recovery state (`scripts/power-control.sh`):** Keep each paused service entry in `paused-services.json` until `check.sh` confirms it is active, and report any unrecovered services on `stderr`.
- **Tunnel secret hygiene (`scripts/tunnel-config.sh`):** Replaced CLI `<token>` argument guidance with interactive login, `credentials-file`, `--token-file` (`chmod 600`), and `EnvironmentFile` (`chmod 600`) instructions.

## [0.2.1] - 2026-12-07

### Added
- **Background service & Master Toggle (`Service.qml`, `scripts/power-control.sh`):** Header master switch that pauses all active services and restores only previously active services when re-enabled.
- **Modular QML views (`views/`):** Split the UI into `DashboardView.qml`, `ServicesView.qml`, `LogsView.qml`, and `DashboardOldView.qml` (legacy v1 disabled), widening the popup to `820px` for single-line service tabs.
- **Dashboard v2 (`views/DashboardView.qml`, `scripts/details.sh`):** Collapsible Active Services summary, per-service subtabs, 4 KPI cards (`Active`, `Logins`, `Failed / Errors`, `Memory / CPU`), clickable Login Activity bar chart (`1h`, `6h`, `12h`, `24h`, `7d`, `30d`, `6m`, `1y`), Session Breakdown arc Gauge, Service Details, and Active Peers.
- **4 new services:** Added **Sunshine (+ Moonlight)**, **Gliff** (Hyprland over SSH), **hypr-rdp** (Wayland RDP), and **Tunnel** (`cloudflared` / Pangolin `newt`) with dedicated install/config scripts.
- **Refactored Services & Logs views:** Added `All`/`Active`/`Inactive`/`Autostart` filters, aligned status/autostart pills, and `Flickable` scrolling in `ServicesView.qml`; added `All`/`Errors`/`Warnings`/`Logins` filter counts, keyword search, and click-to-copy lines in `LogsView.qml` (`scripts/logs.sh`, `scripts/logs-full.sh`).

### Changed
- Moved all inline shell commands out of QML into `scripts/` (`service-control.sh`, `logs.sh`, `logs-full.sh`, `details.sh`, `power-control.sh`).
- Updated `stats.sh` uptime formatting to roll over into days (`d`), months (`mo`), and years (`y`), and improved Tailscale active-tunnel vs. SSH login detection.
- Translated all scripts and documentation to English and updated `preview.png` and `README.md`.

### Security
- Enforced `enable_auth=true` and `0700`/`0600` permissions in `scripts/vnc-config.sh` and `scripts/hypr-rdp-config.sh`, plus shared RFC 8259 `json_escape` in `scripts/lib/common.sh`.

## [0.1.0] - 2026-12-03

- Initial release of OmaReach bar widget plugin.
