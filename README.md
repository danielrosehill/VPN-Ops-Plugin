# VPN Ops

VPN egress for agent tools. Deploy a fail-closed WireGuard egress container (gluetun) on any
Docker host and route CLI jobs (OSINT username sweeps, lookups, scraping) through it, so they
never leave from your own IP and nothing else on the network changes.

## Skills

- `create-egress`: get a WireGuard config (Windscribe config generator walkthrough: location,
  port, keypair; other providers too), turn it into gluetun env without printing keys, deploy the
  container with a loopback-only HTTP proxy, and verify the exit IP and fail-closed behaviour.
- `use-egress`: pre-flight exit-IP check, then run Maigret, Sherlock, curl or any proxy-aware tool
  through the egress.

## Scripts

- `scripts/conf-to-env.py`: WireGuard `.conf` → gluetun `WIREGUARD_*` env lines.
- `scripts/egress-check.sh`: exit org/city through the proxy; fails on the home ISP or a down tunnel.
- `scripts/overlay-paths.sh`: finds your data folder (Public Plugin, Private Overlay standard).

## Your data

`egresses.json` (one entry per egress, no key material) and an optional `profile.env` with your
deployment conventions live in your data folder: `~/.claude-user-data/vpn-ops/` by default, or
the `data_dir` you set.

## Installation

```bash
claude plugins install vpn-ops@danielrosehill
```
