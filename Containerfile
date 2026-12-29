# Upstream image with two changes: init cannot reach the kernel's kill/reboot trigger,
# and /.dockerenv exists (the image looks for it; podman does not create it).
FROM 6321b5d9b4ea7bbdc0f21f7440f27f445429f51c85aeb6d19b8d105f8839534f
COPY --chown=0:2000 --chmod=755 init /system/bin/init
COPY dockerenv /.dockerenv
