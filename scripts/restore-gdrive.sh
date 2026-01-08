#!/bin/bash
# restore-gdrive.sh - Restore Palworld server from Google Drive backup
# Run on VPS: /opt/palworld-server/restore-gdrive.sh

set -e

BACKUP_DIR="/opt/palworld-server/backups"
CONTAINER_NAME="palworld-server"
VOLUME_NAME="palworld-data"
GDRIVE_FOLDER="palworld-backups"
PROJECT_DIR="/opt/palworld-server"

echo "========================================="
echo "Palworld Server - Restore from Google Drive"
echo "========================================="
echo ""

# Check if rclone is configured
if ! rclone listremotes | grep -q "gdrive:"; then
    echo "Error: Google Drive not configured. Run setup-gdrive.sh first."
    exit 1
fi

# List available backups
echo "Available backups in Google Drive:"
echo ""
BACKUPS=$(rclone lsf "gdrive:${GDRIVE_FOLDER}/" --files-only | grep "palworld_backup_" | sort -r)

if [ -z "$BACKUPS" ]; then
    echo "No backups found in Google Drive."
    exit 1
fi

# Display backups with numbers
i=1
while IFS= read -r backup; do
    SIZE=$(rclone size "gdrive:${GDRIVE_FOLDER}/${backup}" --json 2>/dev/null | grep -o '"bytes":[0-9]*' | cut -d: -f2)
    SIZE_MB=$((SIZE / 1024 / 1024))
    echo "  $i) $backup (${SIZE_MB}MB)"
    i=$((i + 1))
done <<< "$BACKUPS"

echo ""
echo "Enter the number of the backup to restore (or 'q' to quit):"
read -r SELECTION

if [ "$SELECTION" = "q" ]; then
    echo "Restore cancelled."
    exit 0
fi

# Validate selection
BACKUP_COUNT=$(echo "$BACKUPS" | wc -l)
if ! [[ "$SELECTION" =~ ^[0-9]+$ ]] || [ "$SELECTION" -lt 1 ] || [ "$SELECTION" -gt "$BACKUP_COUNT" ]; then
    echo "Invalid selection."
    exit 1
fi

# Get selected backup name
SELECTED_BACKUP=$(echo "$BACKUPS" | sed -n "${SELECTION}p")
echo ""
echo "Selected: $SELECTED_BACKUP"
echo ""
echo "WARNING: This will replace the current server data!"
echo "A safety backup will be created before restoring."
echo ""
echo "Continue? (y/n)"
read -r CONFIRM

if [ "$CONFIRM" != "y" ] && [ "$CONFIRM" != "Y" ]; then
    echo "Restore cancelled."
    exit 0
fi

# Create backup directory
mkdir -p "$BACKUP_DIR"

# Stop the server
echo ""
echo "Stopping Palworld server..."
cd "$PROJECT_DIR"
docker compose down 2>/dev/null || true

# Create safety backup before restore
echo "Creating safety backup..."
SAFETY_BACKUP="palworld_pre_restore_$(date +%Y%m%d_%H%M%S).tar.gz"
docker run --rm \
    -v "${VOLUME_NAME}:/data:ro" \
    -v "${BACKUP_DIR}:/backup" \
    alpine:latest \
    tar -czf "/backup/${SAFETY_BACKUP}" -C /data . 2>/dev/null || echo "No existing data to backup"

echo "Safety backup: ${SAFETY_BACKUP}"

# Download backup from Google Drive
echo ""
echo "Downloading backup from Google Drive..."
rclone copy "gdrive:${GDRIVE_FOLDER}/${SELECTED_BACKUP}" "${BACKUP_DIR}/" --progress

# Clear existing data and restore
echo ""
echo "Restoring backup..."
docker run --rm \
    -v "${VOLUME_NAME}:/data" \
    -v "${BACKUP_DIR}:/backup:ro" \
    alpine:latest \
    sh -c "rm -rf /data/* && tar -xzf /backup/${SELECTED_BACKUP} -C /data"

# Remove downloaded backup
rm -f "${BACKUP_DIR}/${SELECTED_BACKUP}"

# Start the server
echo ""
echo "Starting Palworld server..."
docker compose up -d

echo ""
echo "========================================="
echo "Restore completed successfully!"
echo "========================================="
echo ""
echo "Safety backup saved: ${BACKUP_DIR}/${SAFETY_BACKUP}"
echo "Server is starting up..."
echo ""
echo "Check server status: docker logs -f palworld-server"
echo ""
