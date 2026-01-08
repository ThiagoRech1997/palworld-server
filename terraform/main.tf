terraform {
  required_providers {
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
  }
}

# Variables
variable "server_ip" {
  description = "IP address of the VPS server"
  type        = string
}

variable "ssh_user" {
  description = "SSH username for the server"
  type        = string
  default     = "palworld"
}

variable "ssh_private_key_path" {
  description = "Path to the SSH private key"
  type        = string
  default     = "~/.ssh/palworld_rsa"
}

variable "server_name" {
  description = "Name of the Palworld server"
  type        = string
  default     = "My Palworld Server"
}

variable "server_password" {
  description = "Password for the Palworld server"
  type        = string
  sensitive   = true
}

variable "admin_password" {
  description = "Admin/RCON password for the server"
  type        = string
  sensitive   = true
}

variable "players" {
  description = "Maximum number of players"
  type        = number
  default     = 16
}

# Game settings variables
variable "difficulty" {
  description = "Server difficulty (None, Normal, Hard)"
  type        = string
  default     = "None"
}

variable "exp_rate" {
  description = "Experience rate multiplier"
  type        = string
  default     = "1.000000"
}

variable "pal_capture_rate" {
  description = "Pal capture rate multiplier"
  type        = string
  default     = "1.000000"
}

variable "death_penalty" {
  description = "Death penalty type (None, Item, ItemAndEquipment, All)"
  type        = string
  default     = "All"
}

# Null resource to provision the server
resource "null_resource" "palworld_server" {
  # This will trigger re-provisioning when these values change
  triggers = {
    server_name     = var.server_name
    server_password = var.server_password
    admin_password  = var.admin_password
    players         = var.players
    difficulty      = var.difficulty
    exp_rate        = var.exp_rate
    pal_capture_rate = var.pal_capture_rate
    death_penalty   = var.death_penalty
  }

  # Create directories on remote server
  provisioner "remote-exec" {
    inline = [
      "mkdir -p /opt/palworld-server/backups",
      "mkdir -p /opt/palworld-server/data"
    ]

    connection {
      type        = "ssh"
      user        = var.ssh_user
      private_key = file(pathexpand(var.ssh_private_key_path))
      host        = var.server_ip
    }
  }

  # Copy docker-compose.yml
  provisioner "file" {
    source      = "${path.module}/../docker/docker-compose.yml"
    destination = "/opt/palworld-server/docker-compose.yml"

    connection {
      type        = "ssh"
      user        = var.ssh_user
      private_key = file(pathexpand(var.ssh_private_key_path))
      host        = var.server_ip
    }
  }

  # Copy backup script
  provisioner "file" {
    source      = "${path.module}/../scripts/backup.sh"
    destination = "/opt/palworld-server/backup.sh"

    connection {
      type        = "ssh"
      user        = var.ssh_user
      private_key = file(pathexpand(var.ssh_private_key_path))
      host        = var.server_ip
    }
  }

  # Copy backup-gdrive script
  provisioner "file" {
    source      = "${path.module}/../scripts/backup-gdrive.sh"
    destination = "/opt/palworld-server/backup-gdrive.sh"

    connection {
      type        = "ssh"
      user        = var.ssh_user
      private_key = file(pathexpand(var.ssh_private_key_path))
      host        = var.server_ip
    }
  }

  # Copy setup-gdrive script
  provisioner "file" {
    source      = "${path.module}/../scripts/setup-gdrive.sh"
    destination = "/opt/palworld-server/setup-gdrive.sh"

    connection {
      type        = "ssh"
      user        = var.ssh_user
      private_key = file(pathexpand(var.ssh_private_key_path))
      host        = var.server_ip
    }
  }

  # Copy restore-gdrive script
  provisioner "file" {
    source      = "${path.module}/../scripts/restore-gdrive.sh"
    destination = "/opt/palworld-server/restore-gdrive.sh"

    connection {
      type        = "ssh"
      user        = var.ssh_user
      private_key = file(pathexpand(var.ssh_private_key_path))
      host        = var.server_ip
    }
  }

  # Create .env file and start the server
  provisioner "remote-exec" {
    inline = [
      # Create .env file with server configuration
      "cat > /opt/palworld-server/.env << 'EOF'",
      "SERVER_NAME=${var.server_name}",
      "SERVER_PASSWORD=${var.server_password}",
      "ADMIN_PASSWORD=${var.admin_password}",
      "PLAYERS=${var.players}",
      "DIFFICULTY=${var.difficulty}",
      "EXP_RATE=${var.exp_rate}",
      "PAL_CAPTURE_RATE=${var.pal_capture_rate}",
      "DEATH_PENALTY=${var.death_penalty}",
      "EOF",

      # Set proper permissions
      "chmod 600 /opt/palworld-server/.env",
      "chmod +x /opt/palworld-server/*.sh",

      # Start or update the server
      "cd /opt/palworld-server && docker compose up -d --pull=missing"
    ]

    connection {
      type        = "ssh"
      user        = var.ssh_user
      private_key = file(pathexpand(var.ssh_private_key_path))
      host        = var.server_ip
    }
  }
}

# Outputs
output "server_ip" {
  value       = var.server_ip
  description = "IP address of the Palworld server"
}

output "connection_info" {
  value       = "Connect using: ${var.server_ip}:8211"
  description = "Connection string for the Palworld server"
}

output "server_location" {
  value       = "/opt/palworld-server"
  description = "Location of server files on VPS"
}

output "gdrive_setup" {
  value       = "ssh ${var.ssh_user}@${var.server_ip} '/opt/palworld-server/setup-gdrive.sh'"
  description = "Command to setup Google Drive backups"
}
