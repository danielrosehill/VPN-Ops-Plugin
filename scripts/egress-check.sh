#!/usr/bin/env bash
# egress-check.sh <proxy-url> [home-asn-or-org-substring]
# Prints the egress as seen through the proxy and exits 1 if it matches the home ISP
# (or if the proxy is unreachable). Run before every sweep.
set -uo pipefail
PROXY="${1:?proxy url, e.g. http://127.0.0.1:8888}"; HOME_ORG="${2:-}"
j=$(curl -s -m 15 -x "$PROXY" https://ipinfo.io/json) || { echo '{"ok":false,"error":"proxy unreachable (tunnel down = fail-closed)"}'; exit 1; }
org=$(jq -r '.org // ""' <<<"$j"); city=$(jq -r '.city // ""' <<<"$j"); cc=$(jq -r '.country // ""' <<<"$j")
if [[ -n "$HOME_ORG" && "$org" == *"$HOME_ORG"* ]]; then
  jq -nc --arg org "$org" '{ok:false,error:"egress is the home ISP",org:$org}'; exit 1; fi
jq -nc --arg org "$org" --arg city "$city" --arg cc "$cc" '{ok:true,org:$org,city:$city,country:$cc}'
