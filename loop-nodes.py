"""Usage: loop-nodes.py host | container PID | pad-minors | pads PID

host: allocate the loop devices up front, so Android need not wait for hotplug events.
container: create their nodes in the container's /dev (setns keeps every path inside it).
pad-minors: print the input minors the container should be allowed to use for gamepads.
pads: keep the container's gamepads in step with Steam's until the container exits.
"""
import errno
import fcntl
import os
import re
import select
import stat
import sys
import time

COUNT = 64
LOOP_CTL_ADD = 0x4C80


def host():
    fd = os.open("/dev/loop-control", os.O_RDWR | os.O_CLOEXEC)
    for i in range(COUNT):
        try:
            fcntl.ioctl(fd, LOOP_CTL_ADD, i)
        except OSError as e:
            if e.errno != errno.EEXIST:
                raise


def container(pid):
    ns = os.open(f"/proc/{pid}/ns/mnt", os.O_RDONLY)
    if os.fstat(ns).st_ino == os.stat("/proc/self/ns/mnt").st_ino:
        sys.exit("refusing to run in the host mount namespace")
    heap = os.stat("/dev/dma_heap/system").st_rdev  # The major number is dynamic; read the host's.
    os.setns(ns, os.CLONE_NEWNS)
    os.umask(0)
    nodes = [("/dev/loop-control", stat.S_IFCHR | 0o600, os.makedev(10, 237))]
    nodes += [(f"/dev/block/loop{i}", stat.S_IFBLK | 0o600, os.makedev(7, i)) for i in range(COUNT)]
    # The regular image creates these itself; the TV image does not.
    nodes += [
        ("/dev/fuse", stat.S_IFCHR | 0o666, os.makedev(10, 229)),
        ("/dev/tun", stat.S_IFCHR | 0o660, os.makedev(10, 200)),
        ("/dev/hw_random", stat.S_IFCHR | 0o444, os.makedev(10, 183)),
        # Shared memory for media buffers. Without it, video decoders receive corrupted input.
        ("/dev/dma_heap/system", stat.S_IFCHR | 0o444, heap),
    ]
    # Last on purpose: tv-entry.sh waits for this one.
    nodes.append(("/dev/dri/renderD128", stat.S_IFCHR | 0o666, os.makedev(226, 128)))
    # Early init may still replace /dev, so keep filling gaps for a few seconds.
    end = time.monotonic() + 6
    while time.monotonic() < end:
        try:
            for name in ("block", "dri", "dma_heap"):
                os.makedirs(f"/dev/{name}", 0o755, exist_ok=True)
            for path, mode, dev in nodes:
                if not os.path.lexists(path):
                    os.mknod(path, mode, dev)
        except OSError:
            pass
        time.sleep(0.05)


def parse_devices(text):
    """Yield (event number, is Steam's virtual gamepad, is any joystick) from /proc/bus/input/devices."""
    for block in text.split("\n\n"):
        event = re.search(r"^H: Handlers=.*\bevent(\d+)\b", block, re.M)
        if event:
            steam = re.search(r"^I: .*Vendor=28de Product=11ff\b", block, re.M)
            joystick = re.search(r"^H: Handlers=.*\bjs\d+\b", block, re.M)
            yield int(event[1]), bool(steam), bool(joystick)


def pad_minors():
    # Event numbers a gamepad may get while Android runs: all but those of the Deck's other devices.
    with open("/proc/bus/input/devices") as f:
        taken = {n for n, _, joystick in parse_devices(f.read()) if not joystick}
    print(*(64 + n for n in range(32) if n not in taken))


def pads(pid):
    """Mirror Steam's virtual gamepads, one per controller, into the container until it exits."""
    alive = select.poll()
    alive.register(os.pidfd_open(pid), select.POLLIN)
    devices = open("/proc/bus/input/devices")  # Opened before setns, so it stays the host's.
    ns = os.open(f"/proc/{pid}/ns/mnt", os.O_RDONLY)
    if os.fstat(ns).st_ino == os.stat("/proc/self/ns/mnt").st_ino:
        sys.exit("refusing to run in the host mount namespace")
    os.setns(ns, os.CLONE_NEWNS)
    os.umask(0)
    # Never create /dev/input here. If it exists early, init watches it, opens the composer's
    # FIFOs and blocks forever. The composer creates the directory once that danger has passed.
    while not os.path.exists("/dev/input/wl_touch_events"):
        if alive.poll(100):
            return
    present = set()
    while True:
        devices.seek(0)
        wanted = {n for n, steam, _ in parse_devices(devices.read()) if steam and n < 32}
        for n in present - wanted:
            try:
                os.unlink(f"/dev/input/event{n}")
            except FileNotFoundError:
                pass
        for n in wanted - present:
            try:
                os.mknod(f"/dev/input/event{n}", stat.S_IFCHR | 0o666, os.makedev(13, 64 + n))
            except FileExistsError:
                pass
        present = wanted
        if alive.poll(1000):
            return


if sys.argv[1] == "host":
    host()
elif sys.argv[1] == "pad-minors":
    pad_minors()
elif sys.argv[1] == "pads":
    pads(int(sys.argv[2]))
else:
    container(int(sys.argv[2]))
