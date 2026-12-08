---
name: tor-egress
description: Add a Tor network egress (SOCKS5 + HTTP CONNECT proxy) on a Docker host, alongside VPN egresses, and check it really exits via Tor.
---

# Tor egress

A Tor client exposed as a proxy, for jobs where even a VPN provider shouldn't be able to tie the
traffic to the user's account: OSINT lookups, checking how a site looks from an anonymous
visitor, reaching `.onion` addresses. It runs in the multi-country container from `create-egress`
(one more process, no keys, nothing to generate) or on its own.

| Port | Protocol | Notes |
|---|---|---|
| `9050` | SOCKS5 | Use with remote DNS (`--socks5-hostname`, browser "proxy DNS"), or names leak to the local resolver. `.onion` works only this way |
| `8118` | HTTP CONNECT (`HTTPTunnelPort`) | HTTPS only: plain-HTTP proxying is refused. For tools that only speak HTTP proxies |

## Inputs

- The Docker host and the multi-country stack, if there is one (data folder `egresses.json`, resolved with
  `CLAUDE_PLUGIN_DATA="${CLAUDE_PLUGIN_DATA}" PLUGIN_DATA_OVERRIDE="${user_config.data_dir}" bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay-paths.sh" dir`).
- Bind address (loopback or the host's LAN address; never `0.0.0.0` on a public interface).

## Steps

1. **In the multi-country stack** (preferred): its template already supports Tor. In
   `docker-compose.yml`, uncomment `TOR_SOCKS_PORT` / `TOR_HTTP_PORT`, keep the `/var/lib/tor`
   tmpfs, add the two port lines bound to the chosen address, and append the Tor check to the
   healthcheck:
   `curl -fsS -m 25 --socks5-hostname 127.0.0.1:9050 https://check.torproject.org/api/ip | grep -q '"IsTor":true'`.
   Raise `start_period` to about 120 s for the first bootstrap. Rebuild: `docker compose build && docker compose up -d`.
   **Standalone:** the same template with an empty `EGRESS_LIST` runs Tor alone.
2. **Wait for bootstrap:** `docker logs <name> | grep Bootstrapped` reaches `100% (done)`, usually
   within a minute.
3. **Verify it exits via Tor**, both ports:
   - `curl -s --socks5-hostname <addr>:9050 https://check.torproject.org/api/ip` returns `"IsTor":true`
   - `curl -s -x http://<addr>:8118 https://check.torproject.org/api/ip` returns `"IsTor":true`
   `egress-check.sh` works too (it only checks that the exit isn't the home ISP), but the Tor
   check is the real test.
4. **Record** it in `egresses.json` as `{name: "<stack>/tor", proxy: "http://<addr>:8118",
   socks5: "<addr>:9050", provider: "Tor", engine: "tor (ClientOnly)", agent_use: true, ...}`.

## Notes

- The torrc the template writes: `ClientOnly 1` (never a relay or exit), state in tmpfs, `SocksPolicy`
  limited to private address ranges, so only the LAN and the host can use it.
- The exit IP and country change between circuits. For a job that needs one stable identity, use a
  VPN egress instead. For a fresh identity, restart the container (no ControlPort is exposed).
- Many sites block or CAPTCHA Tor exits. Don't try to get around a CAPTCHA: switch to a VPN egress.
- Tor hides the IP, not the account: signing in to anything personal through it identifies the user.
- Keep usage light; Tor is shared volunteer bandwidth. No bulk downloads or large sweeps through it.
