# Runs before Android's init in the TV image. The TV build has no container support of its own,
# so the regular build's static pre-init sets up /dev, binderfs, /etc and waydroid.prop first.
/system/bin/waydroid-preinit-docker "$@" || exit 1
# The host side (loop-nodes.py) fills in device nodes; init must not start without the GPU.
n=0
while [ ! -c /dev/dri/renderD128 ] && [ $n -lt 100 ]; do sleep 0.05; n=$((n + 1)); done
unset LD_LIBRARY_PATH
exec /init
