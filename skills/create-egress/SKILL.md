---
name: create-egress
description: Create VPN egresses for agent tools or browsing - fail-closed WireGuard proxies, one country or several in one container (Windscribe, any .conf).
---

# Create a VPN egress

An **egress** is a WireGuard tunnel exposed as a proxy on a Docker host. Tools send traffic through
it (`--proxy`, `HTTPS_PROXY`, a browser proxy switcher); nothing else on the host or network
changes, and a down tunnel means failed connections, never a leak from the home IP.

Two modes; pick one per stack:

| Mode | Engine | Use when | Proxy |
|---|---|---|---|
| **single** | gluetun (kernel WireGuard, firewall kill switch) | one country, the strictest isolation, e.g. an OSINT egress | HTTP on `127.0.0.1:<port>` |
| **multi** | wireproxy, one userspace tunnel per country, all in one container | several countries at once (UK, US, ...), for tools or a browser | HTTP `888x` + SOCKS5 `108x` per country |

Use it for OSINT sweeps, lookups and scraping that should not come from the user's own IP,
geo-specific browsing, and whenever a router-level VPN is off, bypassed or not wanted for one job.

## Inputs

- **Docker host** to run on (local, or a server reached by the user's usual remote-shell tool).
- **Stack name**, kebab-case (e.g. `osint-egress`, `egress-proxies`). Also the container name.
- **Countries / servers**, and per country whether agents may use it (the user may reserve some,
  e.g. a streaming country, for their own use only).
- **Bind address**: loopback for tools on the host; the host's LAN address for other devices. Never `0.0.0.0` on a host with a public interface.
- **Secret store** the user uses for runtime secrets (env var injection, Infisical, 1Password CLI).

## Data storage

Each egress is recorded in `egresses.json` in the plugin's data folder:
`CLAUDE_PLUGIN_DATA="${CLAUDE_PLUGIN_DATA}" PLUGIN_DATA_OVERRIDE="${user_config.data_dir}" bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay-paths.sh" dir`.
Entry: `{name, host, proxy, socks5, provider, server, port, public_key_prefix, exit_seen, home_org, agent_use, engine, stack_path, secret_names, created}`.
No key material is ever written there. Read `profile.env` in the same folder for the user's
deployment conventions (stack root, register, logging) and follow them over the defaults below.

## Steps

1. **Get WireGuard configs.** The user does this unless they are already signed in to the provider
   in a browser the agent drives, and has asked the agent to generate them. The agent never enters
   the provider password. Generating a keypair creates an access key on the user's account: get a
   yes in chat first.
   - **Windscribe** (Pro or Build-A-Plan; the latter only offers its paid locations):
     https://windscribe.com/myaccount/config-generator → tabs **OpenVPN / IKEv2 / WireGuard**: use
     **WireGuard**. Three choices, then **Generate Config** shows the config and **Download Config**
     saves `Windscribe-<City>-<Nickname>-WG.conf`:

     | Field | Options (checked 2026-12-08) | Choose |
     |---|---|---|
     | Location | One entry per server, `City - Nickname` (e.g. `London - Crumpets`, `New York - Big Apple`). Israel has one: `Tel Aviv - Jaffa` | The country the target sites expect |
     | Port | `443`, `80`, `53`, `123`, `1194`, `65142` (UDP) | `443` by default. `53` or `123` when the host's network blocks other UDP; `65142` or `1194` if 443 is filtered |
     | Keypair | `Generate new keypair`, or one of the account's existing keypairs (listed by public key) | See the keypair rules below |

     Below the form, **Generated Keypairs** lists each keypair's public key with Copy and Delete.
     Deleting a keypair kills every tunnel using it.
   - **Keypair rules (Windscribe, verified 2026-12-08):**
     - The account holds at most **five keypairs**. At five, Generate Config with "Generate new
       keypair" silently does nothing (the page only re-fetches the key list).
     - **One keypair can serve several servers at once**: four tunnels on one key to four different
       cities stayed up together. So for a multi-country stack, generate one new keypair and pick it
       for every other country.
     - Don't put two tunnels on the same key *and* the same server (e.g. the router and an egress
       both on `New York - Empire` with one key): they replace each other's session.
     - Before deleting a keypair to free a slot, find out what uses it (the router's `wg show <if>
       public-key`, other devices). An unknown key may be on a phone or laptop: ask the user.
   - Mullvad, Proton and others: their WireGuard config generator; check their device/key limits.
   - Store each `.conf` in the user's password manager before anything else, then shred the
     downloaded copies once the secret store has them. Never paste a config into chat.
2. **Convert without printing values.**
   - single: `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/conf-to-env.py" <file.conf> > <tmp, mode 600>`
     gives the six `WIREGUARD_*` values (endpoint resolved to an IP, IPv4 addresses only).
   - multi: base64 each whole `.conf` into `EGRESS_WG_<CC>_CONF_B64` (one secret per country).
   Load the values into the user's secret store, then shred the tmp files and `.conf` copies.
3. **Render the stack** into the host's stack folder.
   - single: `STACK=<name> TZ=<tz> PROXY_PORT=<port> envsubst '$STACK $TZ $PROXY_PORT' < "${CLAUDE_SKILL_DIR}/templates/single-docker-compose.yml" > docker-compose.yml`.
   - multi: copy `${CLAUDE_SKILL_DIR}/templates/multi/{Dockerfile,entrypoint.sh}`, then
     `STACK=<name> TZ=<tz> EGRESS_LIST="UK:8881:1081 US:8882:1082" envsubst '$STACK $TZ $EGRESS_LIST' < "${CLAUDE_SKILL_DIR}/templates/multi/docker-compose.yml" > docker-compose.yml`
     and replace the commented `ports:` lines with one HTTP and one SOCKS5 line per country, bound
     to the chosen address. The image is built on the Docker host (`docker compose build`); the
     official wireproxy image is distroless and runs only one tunnel, so the Dockerfile copies its
     binary into Alpine with an entrypoint that starts one wireproxy per country.
   Add a `.gitignore` with `data/` and `.env`, write `.env` (mode 600) from the secret store, give
   the network an explicit subnet if the host's default pools are exhausted, put the stack under
   version control and register it the way the host's other stacks are.
4. **Start and verify the tunnels themselves**, not just "Up": `docker compose up -d`, then
   - single: `docker logs --tail 30 <name>` shows `Public IP address is …` in the chosen location.
   - multi: the container reports `healthy` (each tunnel's `/readyz`, which pings 1.1.1.1 through it).
5. **Verify every egress from the host**, all at once for multi:
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/egress-check.sh" <proxy-url> "<home ISP org or ASN>"` per
   proxy. Each must return `ok: true` with the expected city, not the home ISP. Check SOCKS5 too
   (`curl --socks5-hostname <addr> https://ipinfo.io/json`). If other tunnels share a keypair,
   re-check after a minute and confirm the other tunnels (router, other stacks) still handshake.
6. **Verify fail-closed.**
   - single: `docker exec <name> ip link set tun0 down` (gluetun's WireGuard interface is `tun0`,
     not `wg0`), re-run step 5 and confirm it fails, then `docker restart <name>` and confirm it passes.
   - multi: wireproxy has no route outside its tunnel by construction; confirm a stopped container
     gives connection refused rather than a direct connection.
7. **Record** each egress in `egresses.json` (with `agent_use: false` for any the user reserves)
   and in the host's own change log. Report: proxy URLs, cities and provider orgs seen in step 5,
   and where the secrets live.

## Notes

- DNS: gluetun resolves through the tunnel; wireproxy uses the DNS in the `.conf` through the tunnel.
  For browsers, use SOCKS5 with "proxy DNS" on.
- gluetun auto-updates are fine (a broken update fails closed). The multi image is local: opt it out
  of Watchtower and refresh with `docker compose build --pull`.
- TVs and streaming boxes can't use a proxy; for them, a router-level VPN or SSID is the route.
- Running this changes nothing for other traffic on the host or network.
