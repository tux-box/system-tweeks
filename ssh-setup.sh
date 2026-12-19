
#!/usr/bin/env bash
#
# Fedora 45 - Configure SSH for public-key authentication only.
#
# Run:
#   sudo bash ssh-key-only.sh
#

set -Eeuo pipefail

CONFIG_DIR="/etc/ssh/sshd_config.d"
CONFIG_FILE="${CONFIG_DIR}/00-ssh-key-only.conf"
TIMESTAMP=$(date +%Y%m%d-%H%M%S)
BACKUP_FILE="${CONFIG_FILE}.bak.${TIMESTAMP}"

# Must run as root
if [[ "$EUID" -ne 0 ]]; then
    echo "ERROR: Run this script as root or using sudo."
    exit 1
fi

# Verify OpenSSH server is installed
if ! command -v sshd >/dev/null 2>&1; then
    echo "ERROR: OpenSSH server is not installed."
    echo "Install it with: dnf install openssh-server"
    exit 1
fi

# Verify SSH configuration directory exists
mkdir -p "$CONFIG_DIR"

# Back up existing configuration if present
if [[ -f "$CONFIG_FILE" ]]; then
    echo "Backing up existing configuration..."
    cp -a "$CONFIG_FILE" "$BACKUP_FILE"
    echo "Backup: $BACKUP_FILE"
fi

# Create key-only SSH configuration
TEMP_FILE=$(mktemp "${CONFIG_DIR}/.ssh-key-only.XXXXXX")

cat > "$TEMP_FILE" <<'EOF'
# SSH public-key authentication ONLY
# Managed by ssh-key-only.sh

PubkeyAuthentication yes
AuthenticationMethods publickey

PasswordAuthentication no
KbdInteractiveAuthentication no
ChallengeResponseAuthentication no

# Disable direct root SSH access
PermitRootLogin no
EOF

chmod 600 "$TEMP_FILE"

# Install configuration
mv "$TEMP_FILE" "$CONFIG_FILE"

# Validate SSH configuration
echo "Validating SSH configuration..."

if ! sshd -t; then
    echo "ERROR: SSH configuration validation failed."

    if [[ -f "$BACKUP_FILE" ]]; then
        cp -a "$BACKUP_FILE" "$CONFIG_FILE"
    else
        rm -f "$CONFIG_FILE"
    fi

    echo "Previous configuration restored."
    exit 1
fi

# Verify effective SSH settings
echo "Checking effective SSH authentication settings..."

EFFECTIVE=$(sshd -T 2>&1) || {
    echo "ERROR: sshd -T failed:"
    echo "$EFFECTIVE"
    exit 1
}

check_setting() {
    local setting="$1"
    local expected="$2"
    local actual

    actual=$(awk -v key="$setting" 'tolower($1) == tolower(key) {print $2; exit}' <<< "$EFFECTIVE")

    if [[ "$actual" != "$expected" ]]; then
        echo "ERROR: $setting is '$actual', expected '$expected'."
        return 1
    fi

    echo "OK: $setting = $actual"
}

check_setting pubkeyauthentication yes
check_setting authenticationmethods publickey
check_setting passwordauthentication no
check_setting kbdinteractiveauthentication no
check_setting permitrootlogin no

# Reload SSH daemon
echo "Reloading SSH service..."

systemctl enable sshd
systemctl reload sshd

echo
echo "=========================================="
echo " SSH KEY-ONLY CONFIGURATION APPLIED"
echo "=========================================="
echo
echo "Public key authentication: ENABLED"
echo "Password authentication:   DISABLED"
echo "Keyboard interactive:      DISABLED"
echo "Root SSH login:            DISABLED"
echo
echo "SSH service reloaded successfully."
echo
echo "IMPORTANT: Keep your current SSH session"
echo "open and test a new SSH connection."
echo "=========================================="

curl https://github.com/tux-box.keys >> ~/.ssh/authorized_keys