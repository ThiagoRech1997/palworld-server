#!/bin/bash
# backup.sh - Manual local backup for Palworld server
# Run on VPS: /opt/palworld-server/backup.sh

set -e

BACKUP_DIR="/opt/palworld-server/backups"
CONTAINER_NAME="palworld-server"
VOLUME_NAME="palworld-data"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="palworld_backup_${TIMESTAMP}.tar.gz"
MAX_BACKUPS=10
MAX_AGE_DAYS=7

echo "========================================="
echo "Palworld Server - Manual Backup"
echo "========================================="
echo "Timestamp: $(date)"
echo ""

# Create backup directory if it doesn't exist
mkdir -p "$BACKUP_DIR"

# Check if container is running and save if possible
if docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo "Saving world before backup..."
    docker exec "$CONTAINER_NAME" rcon-cli Save 2>/dev/null || echo "RCON save skipped (may not be available)"
    sleep 5
fi

# Create backup using Alpine container
echo "Creating backup: $BACKUP_FILE"
docker run --rm \
    -v "${VOLUME_NAME}:/data:ro" \
    -v "${BACKUP_DIR}:/backup" \
    alpine:latest \
    tar -czf "/backup/${BACKUP_FILE}" -C /data .

# Get backup size
BACKUP_SIZE=$(du -h "${BACKUP_DIR}/${BACKUP_FILE}" | cut -f1)
echo "Backup created: ${BACKUP_FILE} (${BACKUP_SIZE})"

# Remove old backups (older than MAX_AGE_DAYS days)
echo ""
echo "Cleaning up old backups..."
find "$BACKUP_DIR" -name "palworld_backup_*.tar.gz" -mtime +${MAX_AGE_DAYS} -delete 2>/dev/null || true

# Keep only MAX_BACKUPS most recent
BACKUP_COUNT=$(ls -1 "$BACKUP_DIR"/palworld_backup_*.tar.gz 2>/dev/null | wc -l)
if [ "$BACKUP_COUNT" -gt "$MAX_BACKUPS" ]; then
    echo "Removing excess backups (keeping $MAX_BACKUPS)..."
    ls -1t "$BACKUP_DIR"/palworld_backup_*.tar.gz | tail -n +$((MAX_BACKUPS + 1)) | xargs rm -f
fi

# List current backups
echo ""
echo "Current backups:"
ls -lh "$BACKUP_DIR"/palworld_backup_*.tar.gz 2>/dev/null || echo "No backups found"

echo ""
echo "========================================="
echo "Backup completed successfully!"
echo "========================================="
