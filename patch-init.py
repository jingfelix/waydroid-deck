"""Usage: patch-init.py SRC DST SHA256_OF_RESULT. Redirects init's sysrq path to a harmless file name."""
import hashlib
import sys

OLD, NEW = b"/proc/sysrq-trigger", b"/dev/sysrq-disabled"

data = open(sys.argv[1], "rb").read()
if len(OLD) != len(NEW) or data.count(OLD) != 1:
    sys.exit("init does not look as expected")
data = data.replace(OLD, NEW)
if hashlib.sha256(data).hexdigest() != sys.argv[3]:
    sys.exit("patched init has the wrong checksum")
open(sys.argv[2], "wb").write(data)
