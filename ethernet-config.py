"""Usage: ethernet-config.py FILE IP GATEWAY DNS. Writes Android's static config for eth0."""
import struct
import sys


def s(text):
    raw = text.encode()
    return struct.pack(">H", len(raw)) + raw


def i(value):
    return struct.pack(">i", value)


path, ip, gateway, dns = sys.argv[1:]
data = i(3) + s("ipAssignment") + s("STATIC")
data += s("linkAddress") + s(ip) + i(16)
data += s("gateway") + i(1) + s("0.0.0.0") + i(0) + i(1) + s(gateway)
data += s("dns") + s(dns) + s("proxySettings") + s("NONE") + s("id") + s("eth0") + s("eos")
open(path, "wb").write(data)
