#!/bin/bash
# setup-gdrive.sh - Setup Google Drive backup with rclone
# Run on VPS: /opt/palworld-server/setup-gdrive.sh

set -e

echo "========================================="
echo "Palworld Server - Google Drive Setup"
echo "========================================="
echo ""

# Install rclone if not present
if ! command -v rclone &>/dev/null; then
    echo "Installing rclone..."
    curl https://rclone.org/install.sh | sudo bash
    echo "rclone installed successfully"
else
    echo "rclone is already installed"
fi

echo ""
echo "Now we'll configure Google Drive access."
echo "This will open an authentication flow."
echo ""

# Configure rclone for Google Drive
rclone config create gdrive drive

echo ""
echo "========================================="
echo "Google Drive configured!"
echo "========================================="
echo ""
echo "Testing connection..."
rclone lsd gdrive: 2>/dev/null && echo "Connection successful!" || echo "Connection test failed"

echo ""
echo "Would you like to setup automatic daily backups? (y/n)"
read -r SETUP_CRON

if [ "$SETUP_CRON" = "y" ] || [ "$SETUP_CRON" = "Y" ]; then
    # Add cron job for daily backup at 4 AM
    CRON_JOB="0 4 * * * /opt/palworld-server/backup-gdrive.sh >> /var/log/palworld-backup.log 2>&1"

    # Check if cron job already exists
    if crontab -l 2>/dev/null | grep -q "backup-gdrive.sh"; then
        echo "Cron job already exists"
    else
        (crontab -l 2>/dev/null; echo "$CRON_JOB") | crontab -
        echo "Cron job added: Daily backup at 4 AM"
    fi
fi

echo ""
echo "========================================="
echo "Setup Complete!"
echo "========================================="
echo ""
echo "Available commands:"
echo "  Manual backup:  /opt/palworld-server/backup-gdrive.sh"
echo "  Restore backup: /opt/palworld-server/restore-gdrive.sh"
echo "  List backups:   rclone ls gdrive:palworld-backups/"
echo ""
