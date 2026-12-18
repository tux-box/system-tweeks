
#!/usr/bin/env bash
set -euo pipefail

CONFIG_DIR="/etc/systemd/logind.conf.d"
CONFIG_FILE="${CONFIG_DIR}/99-disable-lid-sleep.conf"

echo "========================================"
echo " Fedora Server - Disable Lid Sleep"
echo "========================================"

# Require root
if [[ "$EUID" -ne 0 ]]; then
    echo "Please run this script with sudo."
    exit 1
fi

# Create configuration directory
mkdir -p "$CONFIG_DIR"

# Configure lid switch behavior
cat > "$CONFIG_FILE" <<'EOF'
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
EOF

echo "[OK] Lid sleep configuration created."

# Restart systemd-logind
echo "[INFO] Restarting systemd-logind..."
systemctl restart systemd-logind

echo
echo "========================================"
echo " Configuration Complete"
echo "========================================"
echo "Lid close on battery:  Disabled suspend"
echo "Lid close on AC:       Disabled suspend"
echo "Lid close when docked: Disabled suspend"
echo
echo "Configuration: $CONFIG_FILE"
echo
echo "Verify with:"
echo "systemd-analyze cat-config systemd/logind.conf"
echo
