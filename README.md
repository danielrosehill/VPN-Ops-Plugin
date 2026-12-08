# VPN Ops

VPN egress for agent tools and browsing. Deploy fail-closed WireGuard egress proxies on any Docker
host: one country in a gluetun container, or several countries in one wireproxy container (HTTP +
SOCKS5 per country), optionally with Tor. Route CLI jobs (OSINT username sweeps, lookups, scraping) or a browser through
them, so traffic never leaves from your own IP and nothing else on the network changes.

## Skills

- `create-egress`: get WireGuard configs (Windscribe config generator walkthrough: location, port,
  keypair, the five-keypair limit and sharing one keypair across countries; other providers too),
  store them without printing keys, deploy single (gluetun) or multi-country (wireproxy) mode, and
  verify every exit and the fail-closed behaviour.
- `tor-egress`: add a Tor client (SOCKS5 + HTTP CONNECT) to the same container or on its own, and
  check it really exits via Tor.
- `use-egress`: pre-flight exit-IP check, then run Maigret, Sherlock, curl or any proxy-aware tool
  through the egress; skips egresses you reserved for your own use.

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
