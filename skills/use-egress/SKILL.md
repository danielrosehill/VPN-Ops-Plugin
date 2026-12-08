---
name: use-egress
description: Run a CLI tool, OSINT sweep (Maigret, Sherlock) or curl lookup through a VPN egress proxy, checking the exit IP first.
---

# Use a VPN egress

Route one job through an egress made by `create-egress`, so it never leaves from the user's own IP.

## Inputs

- The job: a command, a username sweep, a lookup.
- Which egress: by name from `egresses.json` (data folder:
  `CLAUDE_PLUGIN_DATA="${CLAUDE_PLUGIN_DATA}" PLUGIN_DATA_OVERRIDE="${user_config.data_dir}" bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay-paths.sh" dir`).
  With one egress, use it. With none, run `create-egress` first. **Never use an egress whose
  entry has `agent_use: false`** (the user reserved it, e.g. for streaming); pick another country
  or ask. For OSINT, prefer a VPN country the target expects (stable exit); use the Tor egress
  (`tor-egress`) when the VPN provider shouldn't see the traffic either, or for `.onion`.

## Steps

1. **Pre-flight, every time, on the egress's host:**
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/egress-check.sh" <proxy> "<home_org>"`.
   If it fails, stop. Don't run the job without the proxy as a fallback.
2. **Run the job with the proxy set explicitly** (don't rely on environment inheritance alone):

   | Tool | How |
   |---|---|
   | Maigret (preferred username sweep; Sherlock fork, more sites) | `uvx maigret <user> --proxy <proxy> --timeout 15 --no-progressbar -J simple --folderoutput <dir>` |
   | Sherlock | `uvx --from sherlock-project sherlock <user> --proxy <proxy> --timeout 15 --print-found --folderoutput <dir>` |
   | curl | `curl -x <proxy> …`, or SOCKS5: `curl --socks5-hostname <addr> …` |
   | Python requests / most CLIs | `HTTPS_PROXY=<proxy> HTTP_PROXY=<proxy> <cmd>` |
   | Playwright / Chromium | launch with `--proxy-server=<proxy>` |
   | Tor | SOCKS5 with remote DNS (`--socks5-hostname <addr>:9050`); HTTP CONNECT `:8118` is HTTPS-only |

3. **Post-check** for long jobs: run step 1 again. If it fails now, mark the results from the
   failure window as suspect.
4. **Report** results with the egress used (name, provider org and city from step 1).

## Notes

- Never sign in to the user's own accounts through an egress for a job meant to be unattributed:
  the account identifies them whatever the IP.
- Username sweeps send many requests to many sites; run one per person, not on a schedule.
- Headless browsers still leak via WebRTC unless disabled; prefer CLI tools.
