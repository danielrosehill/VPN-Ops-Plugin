#!/bin/sh
# For each EGRESS_LIST entry "CC:HTTPPORT:SOCKSPORT", decode $EGRESS_WG_<CC>_CONF_B64 into a
# WireGuard config in tmpfs and start one wireproxy for it. If any tunnel process exits, the
# container exits so Docker restarts it. Key material only ever lives in /run/egress (tmpfs).
set -eu
umask 077
D=/run/egress; mkdir -p "$D"
i=0
for e in $EGRESS_LIST; do
  cc=${e%%:*}; rest=${e#*:}; http=${rest%%:*}; socks=${rest#*:}
  var="EGRESS_WG_${cc}_CONF_B64"; eval "b64=\${$var:-}"
  [ -n "$b64" ] || { echo "missing $var" >&2; exit 1; }
  echo "$b64" | base64 -d > "$D/$cc.conf"
  cat > "$D/$cc.wireproxy" <<CFG
WGConfig = $D/$cc.conf
CheckAlive = 1.1.1.1
CheckAliveInterval = 30

[http]
BindAddress = 0.0.0.0:$http

[Socks5]
BindAddress = 0.0.0.0:$socks
CFG
  info=$((9500 + i)); i=$((i + 1))
  echo "$cc http=$http socks=$socks info=127.0.0.1:$info"
  wireproxy --config "$D/$cc.wireproxy" --info "127.0.0.1:$info" --silent &
done
unset $(env | sed -n 's/^\(EGRESS_WG_[A-Z]*_CONF_B64\)=.*/\1/p') 2>/dev/null || true
# exit as soon as any tunnel dies
while :; do
  for p in $(jobs -p); do kill -0 "$p" 2>/dev/null || { echo "a tunnel exited; restarting container" >&2; exit 1; }; done
  sleep 10
done
