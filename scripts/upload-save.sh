#!/bin/bash
# upload-save.sh - Upload local Palworld save to server
# Run on local machine: ./upload-save.sh <SERVER_IP> <SAVE_PATH> [SSH_USER]
#
# Palworld saves are located at:
#   Windows: %LOCALAPPDATA%/Pal/Saved/SaveGames/<SteamID>/<WorldID>/
#   Linux:   ~/.steam/steam/steamapps/compatdata/1623730/pfx/drive_c/users/steamuser/AppData/Local/Pal/Saved/SaveGames/

set -e

# Arguments
SERVER_IP="${1:-}"
SAVE_PATH="${2:-}"
SSH_USER="${3:-palworld}"
SSH_KEY="${SSH_KEY:-~/.ssh/palworld_rsa}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

print_usage() {
    echo "Usage: $0 <SERVER_IP> <SAVE_PATH> [SSH_USER]"
    echo ""
    echo "Arguments:"
    echo "  SERVER_IP   - IP address of your Palworld server"
    echo "  SAVE_PATH   - Path to your local save folder (containing Level.sav)"
    echo "  SSH_USER    - SSH username (default: palworld)"
    echo ""
    echo "Environment variables:"
    echo "  SSH_KEY     - Path to SSH private key (default: ~/.ssh/palworld_rsa)"
    echo ""
    echo "Example (Windows with Git Bash):"
    echo "  ./upload-save.sh 147.79.87.174 '/c/Users/User/AppData/Local/Pal/Saved/SaveGames/123456789/ABCD1234'"
    echo ""
    echo "Example (Linux):"
    echo "  ./upload-save.sh 147.79.87.174 ~/.steam/steam/steamapps/compatdata/1623730/pfx/drive_c/users/steamuser/AppData/Local/Pal/Saved/SaveGames/123456789/ABCD1234"
    echo ""
    echo "Save folder should contain:"
    echo "  - Level.sav (world data)"
    echo "  - LevelMeta.sav (world metadata)"
    echo "  - Players/ folder (player data)"
}

# Validate arguments
if [ -z "$SERVER_IP" ] || [ -z "$SAVE_PATH" ]; then
    echo -e "${RED}Error: Missing required arguments${NC}"
    echo ""
    print_usage
    exit 1
fi

# Expand paths
SAVE_PATH=$(eval echo "$SAVE_PATH")
SSH_KEY=$(eval echo "$SSH_KEY")

# Check if save path exists
if [ ! -d "$SAVE_PATH" ]; then
    echo -e "${RED}Error: Save path does not exist: $SAVE_PATH${NC}"
    exit 1
fi

# Check for Level.sav
if [ ! -f "$SAVE_PATH/Level.sav" ]; then
    echo -e "${RED}Error: Level.sav not found in save path${NC}"
    echo "Make sure you're pointing to the correct save folder."
    exit 1
fi

# Check SSH key
if [ ! -f "$SSH_KEY" ]; then
    echo -e "${RED}Error: SSH key not found: $SSH_KEY${NC}"
    exit 1
fi

echo "========================================="
echo "Palworld Server - Upload Save"
echo "========================================="
echo ""
echo -e "Server:    ${GREEN}${SERVER_IP}${NC}"
echo -e "Save path: ${GREEN}${SAVE_PATH}${NC}"
echo -e "SSH user:  ${GREEN}${SSH_USER}${NC}"
echo ""

# Get save folder name (World ID)
WORLD_ID=$(basename "$SAVE_PATH")
echo -e "World ID:  ${YELLOW}${WORLD_ID}${NC}"

# Show save contents
echo ""
echo "Save contents:"
ls -lh "$SAVE_PATH"/ | head -10

echo ""
echo -e "${YELLOW}WARNING: This will replace the server save data!${NC}"
echo "Continue? (y/n)"
read -r CONFIRM

if [ "$CONFIRM" != "y" ] && [ "$CONFIRM" != "Y" ]; then
    echo "Upload cancelled."
    exit 0
fi

# Stop the server
echo ""
echo "Stopping Palworld server..."
ssh -i "$SSH_KEY" "${SSH_USER}@${SERVER_IP}" "cd /opt/palworld-server && docker compose down" || true

# Create backup on server
echo "Creating backup on server..."
ssh -i "$SSH_KEY" "${SSH_USER}@${SERVER_IP}" "/opt/palworld-server/backup.sh" || echo "Backup skipped (no existing data)"

# Create temporary directory on server
TEMP_DIR="/tmp/palworld_upload_$$"
echo "Creating temporary directory..."
ssh -i "$SSH_KEY" "${SSH_USER}@${SERVER_IP}" "mkdir -p $TEMP_DIR"

# Upload save files
echo ""
echo "Uploading save files..."
scp -i "$SSH_KEY" -r "$SAVE_PATH"/* "${SSH_USER}@${SERVER_IP}:${TEMP_DIR}/"

# Copy files into Docker volume
echo "Copying files to server volume..."
ssh -i "$SSH_KEY" "${SSH_USER}@${SERVER_IP}" << EOF
    # Get the save directory path in the volume
    SAVE_DIR="/palworld/Pal/Saved/SaveGames/0/${WORLD_ID}"

    # Copy files using docker
    docker run --rm \
        -v palworld-data:/palworld \
        -v ${TEMP_DIR}:/upload:ro \
        alpine:latest \
        sh -c "mkdir -p \${SAVE_DIR} && cp -r /upload/* \${SAVE_DIR}/"

    # Cleanup temp directory
    rm -rf ${TEMP_DIR}
EOF

# Start the server
echo ""
echo "Starting Palworld server..."
ssh -i "$SSH_KEY" "${SSH_USER}@${SERVER_IP}" "cd /opt/palworld-server && docker compose up -d"

echo ""
echo "========================================="
echo -e "${GREEN}Upload completed successfully!${NC}"
echo "========================================="
echo ""
echo "Server is starting up..."
echo "Check logs: ssh -i $SSH_KEY ${SSH_USER}@${SERVER_IP} 'docker logs -f palworld-server'"
echo ""
