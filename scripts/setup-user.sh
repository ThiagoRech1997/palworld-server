#!/bin/bash
# setup-user.sh - Initial VPS setup for Palworld server
# Run this script as root on your VPS: sudo bash setup-user.sh

set -e

USERNAME="palworld"
HOME_DIR="/home/$USERNAME"
PROJECT_DIR="/opt/palworld-server"

echo "========================================="
echo "Palworld Server - VPS Setup"
echo "========================================="

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo "Error: Please run this script as root (sudo bash setup-user.sh)"
    exit 1
fi

# Create user if it doesn't exist
if id "$USERNAME" &>/dev/null; then
    echo "User '$USERNAME' already exists"
else
    echo "Creating user '$USERNAME'..."
    useradd -m -s /bin/bash "$USERNAME"
    echo "User '$USERNAME' created successfully"
fi

# Setup SSH directory and keys
echo "Setting up SSH keys..."
mkdir -p "$HOME_DIR/.ssh"
chmod 700 "$HOME_DIR/.ssh"

# Generate SSH key pair for deployment
if [ ! -f "$HOME_DIR/.ssh/id_rsa" ]; then
    ssh-keygen -t rsa -b 4096 -f "$HOME_DIR/.ssh/id_rsa" -N "" -C "palworld-server-deploy"
    cat "$HOME_DIR/.ssh/id_rsa.pub" >> "$HOME_DIR/.ssh/authorized_keys"
    chmod 600 "$HOME_DIR/.ssh/authorized_keys"
    echo "SSH keys generated"
else
    echo "SSH keys already exist"
fi

# Install Docker if not present
if ! command -v docker &>/dev/null; then
    echo "Installing Docker..."
    apt-get update
    apt-get install -y apt-transport-https ca-certificates curl gnupg lsb-release

    # Add Docker's official GPG key
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
    chmod a+r /etc/apt/keyrings/docker.asc

    # Add Docker repository
    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
      $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
      tee /etc/apt/sources.list.d/docker.list > /dev/null

    apt-get update
    apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

    echo "Docker installed successfully"
else
    echo "Docker is already installed"
fi

# Add user to docker group
usermod -aG docker "$USERNAME"
echo "User '$USERNAME' added to docker group"

# Create project directories
echo "Creating project directories..."
mkdir -p "$PROJECT_DIR"/{backups,data}
chown -R "$USERNAME:$USERNAME" "$PROJECT_DIR"
chmod -R 755 "$PROJECT_DIR"

# Setup sudoers for specific commands (optional)
echo "Setting up sudoers..."
cat > /etc/sudoers.d/palworld << EOF
# Allow palworld user to manage firewall and docker without password
$USERNAME ALL=(ALL) NOPASSWD: /usr/sbin/ufw
$USERNAME ALL=(ALL) NOPASSWD: /usr/bin/systemctl restart docker
$USERNAME ALL=(ALL) NOPASSWD: /usr/bin/systemctl status docker
EOF
chmod 440 /etc/sudoers.d/palworld

# Configure firewall
echo "Configuring firewall..."
if command -v ufw &>/dev/null; then
    ufw allow 22/tcp comment 'SSH'
    ufw allow 8211/udp comment 'Palworld Game'
    ufw allow 27015/udp comment 'Palworld Query'
    ufw --force enable
    echo "Firewall configured"
else
    echo "UFW not installed, skipping firewall configuration"
fi

# Set ownership
chown -R "$USERNAME:$USERNAME" "$HOME_DIR"

echo ""
echo "========================================="
echo "Setup Complete!"
echo "========================================="
echo ""
echo "IMPORTANT: Save the following private key to your local machine"
echo "Save it as: ~/.ssh/palworld_rsa"
echo ""
echo "--- BEGIN PRIVATE KEY ---"
cat "$HOME_DIR/.ssh/id_rsa"
echo "--- END PRIVATE KEY ---"
echo ""
echo "After saving the key, run on your local machine:"
echo "  chmod 600 ~/.ssh/palworld_rsa"
echo ""
echo "Then you can deploy using Terraform:"
echo "  cd terraform && terraform init && terraform apply"
echo ""
echo "Server will be accessible at: YOUR_IP:8211"
echo "========================================="
