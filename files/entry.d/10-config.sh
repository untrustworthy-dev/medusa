#!/bin/sh
set -eu

CONFIG="/config/config.ini"

PYTHONPATH=/opt/medusa/ext python3 - "$CONFIG" "${MEDUSA_WEBROOT:-}" "${MEDUSA_IP:-0.0.0.0}" "${MEDUSA_PORT:-}" <<'PY'
import ipaddress
import re
import socket
import sys

from configobj import ConfigObj

path, web_root, ip, port = sys.argv[1:]


def resolve(host):
    try:
        return str(ipaddress.ip_address(host))
    except ValueError:
        if re.fullmatch(r"[0-9.]+", host):
            sys.exit(f"MEDUSA_IP '{host}' is not a valid IP")
    for family in (socket.AF_INET, socket.AF_INET6):
        try:
            return socket.getaddrinfo(host, None, family, socket.SOCK_STREAM)[0][4][0]
        except socket.gaierror:
            pass
    sys.exit(f"MEDUSA_IP '{host}' is not an IP and does not resolve")


web_host = resolve(ip)
web_port = int(port) if re.fullmatch(r"[0-9]+", port) and 21 < int(port) < 65535 else 8081

print(f"Setting Medusa web_root to '{web_root}', web_host to {web_host}, web_port to {web_port}")

cfg = ConfigObj(path, encoding='UTF-8', default_encoding='UTF-8')
if 'General' not in cfg:
    cfg['General'] = {}
cfg['General']['web_root'] = web_root
cfg['General']['web_host'] = web_host
cfg['General']['web_port'] = web_port
cfg.filename = path
cfg.write()
PY
