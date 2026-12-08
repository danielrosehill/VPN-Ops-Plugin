#!/usr/bin/env python3
"""Turn a WireGuard .conf into gluetun env lines (KEY=value) on stdout.
Usage: conf-to-env.py <file.conf>   Never logs values; write stdout straight to a 600 file or a secret store."""
import sys, socket, configparser
cp = configparser.ConfigParser(strict=False); cp.optionxform = str
cp.read(sys.argv[1])
i, p = cp["Interface"], cp["Peer"]
host, port = p["Endpoint"].rsplit(":", 1)
try: ip = socket.gethostbyname(host)
except OSError: sys.exit(f"cannot resolve endpoint host {host}")
addrs = ",".join(a.strip() for a in i["Address"].split(",") if ":" not in a)  # IPv4 only
out = {"WIREGUARD_ENDPOINT_IP": ip, "WIREGUARD_ENDPOINT_PORT": port,
       "WIREGUARD_PUBLIC_KEY": p["PublicKey"], "WIREGUARD_PRIVATE_KEY": i["PrivateKey"],
       "WIREGUARD_PRESHARED_KEY": p.get("PresharedKey", ""), "WIREGUARD_ADDRESSES": addrs}
for k, v in out.items(): print(f"{k}={v}")
print(f"# endpoint {host} -> {ip}", file=sys.stderr)
