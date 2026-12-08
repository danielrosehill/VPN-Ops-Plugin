---
name: create-egress
description: Create a VPN egress for agent tools - a fail-closed WireGuard proxy container (Windscribe, Mullvad, any .conf) on a Docker host.
---

# Create a VPN egress

An **egress** is one gluetun container holding one WireGuard tunnel and exposing an HTTP proxy on
the Docker host's loopback. Tools on that host send traffic through it (`--proxy`, `HTTPS_PROXY`);
nothing else on the network changes. gluetun's firewall blocks everything when the tunnel is down,
so a tool aimed at the proxy fails instead of leaking from the home IP.

Use it for OSINT sweeps, lookups and scraping that should not come from the user's own IP, and
whenever a router-level VPN is off, bypassed or not wanted for one job.

## Inputs

- **Docker host** to run on (local, or a server reached by the user's usual remote-shell tool).
- **Stack name**, kebab-case, e.g. `osint-egress`. Also the container name.
- **Location** for the VPN server (e.g. Tel Aviv for Israeli sites).
- **Proxy port** on the host loopback, default `8888` (check it is free).
- **Secret store** the user uses for runtime secrets (env var injection, Infisical, 1Password CLI).

## Data storage

Each egress is recorded in `egresses.json` in the plugin's data folder:
`CLAUDE_PLUGIN_DATA="${CLAUDE_PLUGIN_DATA}" PLUGIN_DATA_OVERRIDE="${user_config.data_dir}" bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay-paths.sh" dir`.
Entry: `{name, host, proxy, provider, server, port, public_key, home_org, stack_path, secret_names, created}`.
No key material is ever written there. Read `profile.env` in the same folder for the user's
deployment conventions (stack root, register, logging) and follow them over the defaults below.

## Steps

1. **Get a WireGuard config. The user does this step** unless they are already signed in to the
   provider in a browser the agent drives. The agent never enters the provider password.
   - **Windscribe** (Pro or Build-A-Plan; the latter only offers its paid locations):
     https://windscribe.com/myaccount/config-generator → tabs **OpenVPN / IKEv2 / WireGuard**: use
     **WireGuard** (this skill's template is WireGuard-only). Three choices, then **Generate Config**
     downloads the `.conf`:

     | Field | Options (checked 2026-12-08) | Choose |
     |---|---|---|
     | Location | One entry per server, `City - Nickname` (e.g. `Amsterdam - Tulip`). Israel has one: `Tel Aviv - Jaffa` | The country the target sites expect. A server another tunnel already uses is fine as long as the key differs |
     | Port | `443`, `80`, `53`, `123`, `1194`, `65142` (UDP) | `443` by default. `53` or `123` when the host's network blocks other UDP; `65142` or `1194` if 443 is filtered |
     | Keypair | `Generate new keypair`, or one of the account's existing keypairs (listed by public key) | **Generate new** for every new egress. Reuse an existing keypair only to re-issue the *same* egress (new location or port, same key) |

     Below the form, **Generated Keypairs** lists each keypair's public key with Copy and Delete.
     Record the egress's public key in `egresses.json` (public keys aren't secret) so the user can
     tell which keypairs are in use and delete unused ones. Deleting a keypair there kills every
     tunnel using it.
   - **One keypair per tunnel.** Two tunnels on one key (say the egress and the router) keep
     replacing each other's session at the server, so both drop packets.
   - Mullvad, Proton and others: their WireGuard config generator; same one-key-per-tunnel rule.
   - The user puts the `.conf` in their password manager (title `<Provider> WireGuard – <stack>`)
     or hands the file over directly. Never paste it into chat.
2. **Convert to env values without printing them:**
   `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/conf-to-env.py" <file.conf> > <secure tmp, mode 600>`.
   It resolves the endpoint hostname to an IP (gluetun's custom provider needs one) and keeps IPv4
   addresses only. Load the six `WIREGUARD_*` values into the user's secret store, then delete the
   tmp file and the `.conf`.
3. **Render the stack** into the host's stack folder:
   `STACK=<name> TZ=<tz> PROXY_PORT=<port> envsubst '$STACK $TZ $PROXY_PORT' < "${CLAUDE_SKILL_DIR}/templates/docker-compose.yml" > docker-compose.yml`.
   Add a `.gitignore` with `data/` and `.env`, write `.env` (mode 600) from the secret store, and
   give the network an explicit subnet if the host's default pools are exhausted. Put the stack
   under version control and register it the way the host's other stacks are.
4. **Start and verify the tunnel itself**, not just "Up":
   `docker compose up -d`, then `docker logs --tail 30 <name>`: look for `Public IP address is …`
   with the chosen location, and no `handshake` errors.
5. **Verify the egress from the host:**
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/egress-check.sh" http://127.0.0.1:<port> "<home ISP org or ASN>"`.
   It must return `ok: true` with the VPN provider's org, not the home ISP.
6. **Verify fail-closed:** `docker exec <name> ip link set tun0 down` (gluetun names the WireGuard interface `tun0`, not `wg0`; check with `docker exec <name> ip -br link`),
   re-run step 5 and confirm it fails, then `docker restart <name>` and confirm step 5 passes again.
7. **Record** the egress in `egresses.json` and in the host's own change log. Report: the proxy URL,
   location, provider org seen in step 5, and where the secret lives.

## Notes

- The proxy binds to `127.0.0.1` only. To share it with the LAN, bind to the LAN address on
  purpose and say so; never `0.0.0.0` on a host with a public interface.
- DNS goes through the tunnel (gluetun's resolver), so lookups don't leak to the home resolver.
- Watchtower-style auto-updates are fine for gluetun; if one breaks the tunnel, the egress fails closed.
- Running this changes nothing for other traffic on the host or network.
