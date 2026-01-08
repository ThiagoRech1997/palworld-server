#!/bin/bash
# backup-gdrive.sh - Backup Palworld server to Google Drive
# Run on VPS: /opt/palworld-server/backup-gdrive.sh

set -e

BACKUP_DIR="/opt/palworld-server/backups"
CONTAINER_NAME="palworld-server"
VOLUME_NAME="palworld-data"
GDRIVE_FOLDER="palworld-backups"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="palworld_backup_${TIMESTAMP}.tar.gz"
MAX_CLOUD_BACKUPS=10

echo "========================================="
echo "Palworld Server - Google Drive Backup"
echo "========================================="
echo "Timestamp: $(date)"
echo ""

# Check if rclone is configured
if ! rclone listremotes | grep -q "gdrive:"; then
    echo "Error: Google Drive not configured. Run setup-gdrive.sh first."
    exit 1
fi

# Create local backup directory
mkdir -p "$BACKUP_DIR"

# Save world if server is running
if docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo "Saving world before backup..."
    docker exec "$CONTAINER_NAME" rcon-cli Save 2>/dev/null || echo "RCON save skipped"
    sleep 5
fi

# Create local backup
echo "Creating local backup: $BACKUP_FILE"
docker run --rm \
    -v "${VOLUME_NAME}:/data:ro" \
    -v "${BACKUP_DIR}:/backup" \
    alpine:latest \
    tar -czf "/backup/${BACKUP_FILE}" -C /data .

BACKUP_SIZE=$(du -h "${BACKUP_DIR}/${BACKUP_FILE}" | cut -f1)
echo "Local backup created: ${BACKUP_SIZE}"

# Upload to Google Drive
echo ""
echo "Uploading to Google Drive..."
rclone copy "${BACKUP_DIR}/${BACKUP_FILE}" "gdrive:${GDRIVE_FOLDER}/" --progress

echo "Upload complete!"

# Remove local backup to save disk space
rm -f "${BACKUP_DIR}/${BACKUP_FILE}"
echo "Local backup removed (saved in cloud only)"

# Clean up old cloud backups (keep only MAX_CLOUD_BACKUPS)
echo ""
echo "Cleaning up old cloud backups..."
CLOUD_BACKUPS=$(rclone lsf "gdrive:${GDRIVE_FOLDER}/" --files-only | grep "palworld_backup_" | sort -r)
BACKUP_COUNT=$(echo "$CLOUD_BACKUPS" | wc -l)

if [ "$BACKUP_COUNT" -gt "$MAX_CLOUD_BACKUPS" ]; then
    echo "Removing old backups (keeping $MAX_CLOUD_BACKUPS)..."
    echo "$CLOUD_BACKUPS" | tail -n +$((MAX_CLOUD_BACKUPS + 1)) | while read -r old_backup; do
        rclone delete "gdrive:${GDRIVE_FOLDER}/${old_backup}"
        echo "Deleted: $old_backup"
    done
fi

# List current cloud backups
echo ""
echo "Current cloud backups:"
rclone ls "gdrive:${GDRIVE_FOLDER}/" | grep "palworld_backup_" || echo "No backups found"

echo ""
echo "========================================="
echo "Google Drive backup completed!"
echo "========================================="
