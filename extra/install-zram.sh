#!/bin/sh
# Installs persistent zram swap on Artix (dinit).
# Usage: ./install-zram.sh            (defaults: 4G, zstd)
#        ZRAM_SIZE=6G ./install-zram.sh
set -eu

SIZE="${ZRAM_SIZE:-4G}"
ALGO="${ZRAM_ALGO:-zstd}"
SWAPPINESS="${ZRAM_SWAPPINESS:-100}"

# Re-run as root if needed
if [ "$(id -u)" -ne 0 ]; then
    exec sudo ZRAM_SIZE="$SIZE" ZRAM_ALGO="$ALGO" ZRAM_SWAPPINESS="$SWAPPINESS" "$0" "$@"
fi

command -v dinitctl >/dev/null 2>&1 || { echo "dinitctl not found: this script is for dinit systems." >&2; exit 1; }

mkdir -p /etc/modules-load.d /etc/sysctl.d /usr/local/bin

echo "==> Writing module-load config"
echo zram > /etc/modules-load.d/zram.conf

echo "==> Writing sysctl tuning"
cat > /etc/sysctl.d/99-zram.conf <<EOF
vm.swappiness=$SWAPPINESS
vm.page-cluster=0
EOF

echo "==> Writing start/stop scripts"
cat > /usr/local/bin/zram-start <<EOF
#!/bin/sh
modprobe zram
echo $ALGO > /sys/block/zram0/comp_algorithm
echo $SIZE > /sys/block/zram0/disksize
mkswap /dev/zram0
swapon -p 100 /dev/zram0
EOF

cat > /usr/local/bin/zram-stop <<'EOF'
#!/bin/sh
swapoff /dev/zram0
echo 1 > /sys/block/zram0/reset
EOF
chmod +x /usr/local/bin/zram-start /usr/local/bin/zram-stop

echo "==> Writing dinit service"
cat > /etc/dinit.d/zram <<'EOF'
type = scripted
command = /usr/local/bin/zram-start
stop-command = /usr/local/bin/zram-stop
restart = false
EOF

echo "==> Checking service"
dinit-check zram

# Tear down any existing zram0 so the service can configure it cleanly
if [ -e /sys/block/zram0 ]; then
    echo "==> Resetting existing zram0"
    swapoff /dev/zram0 2>/dev/null || true
    echo 1 > /sys/block/zram0/reset 2>/dev/null || true
fi

echo "==> Applying sysctl"
sysctl --system >/dev/null

echo "==> Enabling and starting service"
dinitctl enable zram || true
dinitctl start zram || true

echo
zramctl
swapon --show
sysctl vm.swappiness vm.page-cluster
echo
echo "Done. Reboot and run 'zramctl' to confirm it persists."
