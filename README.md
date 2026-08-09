# Palworld Dedicated Server

Infraestrutura completa para hospedar um servidor dedicado de Palworld usando Docker e Terraform.

## Requisitos

- VPS com Ubuntu Server (mínimo 2 cores, 8GB RAM, 100GB disco)
- Docker e Docker Compose instalados
- Terraform instalado localmente
- Portas 8211/UDP e 27015/UDP liberadas no firewall

## Estrutura do Projeto

```
palworld-server/
├── docker/
│   └── docker-compose.yml    # Configuração do container
├── terraform/
│   ├── main.tf               # Infraestrutura como código
│   └── terraform.tfvars.example
├── scripts/
│   ├── setup-user.sh         # Setup inicial da VPS
│   ├── backup.sh             # Backup local manual
│   ├── setup-gdrive.sh       # Configurar Google Drive
│   ├── backup-gdrive.sh      # Backup para Google Drive
│   ├── restore-gdrive.sh     # Restaurar do Google Drive
│   └── upload-save.sh        # Upload de save local
├── .github/
│   └── workflows/
│       └── deploy.yml        # CI/CD com GitHub Actions
└── README.md
```

## Instalação

### 1. Setup Inicial da VPS

Conecte-se à VPS como root e execute:

```bash
curl -sSL https://raw.githubusercontent.com/SEU_USUARIO/palworld-server/main/scripts/setup-user.sh | bash
```

Ou copie o script e execute:

```bash
sudo bash scripts/setup-user.sh
```

**Importante:** Salve a chave SSH privada exibida em `~/.ssh/palworld_rsa`

### 2. Configurar Terraform

```bash
cd terraform

# Copiar exemplo de variáveis
cp terraform.tfvars.example terraform.tfvars

# Editar com suas configurações
nano terraform.tfvars
```

Conteúdo do `terraform.tfvars`:

```hcl
server_ip            = "SEU_IP_VPS"
ssh_user             = "palworld"
ssh_private_key_path = "~/.ssh/palworld_rsa"
server_name          = "Meu Servidor Palworld"
server_password      = "SUA_SENHA"
admin_password       = "SENHA_ADMIN"
players              = 16
```

### 3. Deploy

```bash
cd terraform
terraform init
terraform apply
```

## Conectando ao Servidor

1. Abra Palworld
2. Vá em **Multiplayer** > **Join Multiplayer Game**
3. Insira: `SEU_IP:8211`
4. Digite a senha configurada

## Comandos Úteis

### No Servidor (via SSH)

```bash
# Ver logs do servidor
docker logs -f palworld-server

# Parar servidor
cd /opt/palworld-server && docker compose down

# Iniciar servidor
cd /opt/palworld-server && docker compose up -d

# Reiniciar servidor
cd /opt/palworld-server && docker compose restart

# Backup manual
/opt/palworld-server/backup.sh

# Backup para Google Drive
/opt/palworld-server/backup-gdrive.sh

# Restaurar do Google Drive
/opt/palworld-server/restore-gdrive.sh
```

### RCON (Console Remoto)

```bash
docker exec -it palworld-server rcon-cli

# Comandos disponíveis:
# /Info - Informações do servidor
# /ShowPlayers - Lista de jogadores
# /Broadcast <mensagem> - Mensagem para todos
# /KickPlayer <SteamID> - Expulsar jogador
# /BanPlayer <SteamID> - Banir jogador
# /Save - Salvar mundo
# /Shutdown <segundos> - Desligar servidor
```

## Backups

### Backup Automático

O servidor cria backups automáticos a cada 2 horas, mantendo os últimos 7 dias.

### Backup para Google Drive

1. Configure o rclone:
   ```bash
   /opt/palworld-server/setup-gdrive.sh
   ```

2. Execute backup manual:
   ```bash
   /opt/palworld-server/backup-gdrive.sh
   ```

3. Ou configure backup automático diário (opção no setup)

### Restaurar Backup

```bash
/opt/palworld-server/restore-gdrive.sh
```

## Upload de Save Local

Para migrar seu save local para o servidor:

```bash
# Windows (Git Bash)
./scripts/upload-save.sh SEU_IP "/c/Users/User/AppData/Local/Pal/Saved/SaveGames/123456789/WORLDID"

# Linux
./scripts/upload-save.sh SEU_IP ~/.steam/steam/steamapps/compatdata/1623730/pfx/drive_c/users/steamuser/AppData/Local/Pal/Saved/SaveGames/123456789/WORLDID
```

## CI/CD com GitHub Actions

### Secrets Necessários

Configure no GitHub (Settings > Secrets):

| Secret | Descrição |
|--------|-----------|
| `SSH_PRIVATE_KEY` | Conteúdo da chave `~/.ssh/palworld_rsa` |
| `SERVER_IP` | IP da VPS |
| `PALWORLD_PASSWORD` | Senha do servidor |
| `PALWORLD_ADMIN_PASSWORD` | Senha de admin/RCON |

### Variáveis (Variables)

| Variável | Descrição | Padrão |
|----------|-----------|--------|
| `PALWORLD_SERVER_NAME` | Nome do servidor | - |
| `PALWORLD_MAX_PLAYERS` | Máximo de jogadores | 16 |
| `PALWORLD_DIFFICULTY` | Dificuldade | None |

### Deploy Automático

Qualquer push para `main` que modifique `terraform/`, `docker/` ou `scripts/` dispara o deploy automático.

## Configurações do Jogo

Edite o `.env` na VPS ou as variáveis no Terraform:

| Variável | Descrição | Padrão |
|----------|-----------|--------|
| `DIFFICULTY` | Dificuldade (None, Normal, Hard) | None |
| `EXP_RATE` | Multiplicador de XP | 1.0 |
| `PAL_CAPTURE_RATE` | Taxa de captura | 1.0 |
| `DEATH_PENALTY` | Penalidade de morte | All |
| `PLAYERS` | Máximo de jogadores | 8 |
| `BASE_CAMP_MAX_NUM` | Máximo de bases no mundo | 128 |
| `BASE_CAMP_MAX_NUM_IN_GUILD` | Máximo de bases por guilda | 16 |
| `BASE_CAMP_WORKER_MAX_NUM` | Máximo de Pals trabalhando por base | 64 |

### Novidades da versão 1.0

| Variável | Descrição | Padrão |
|----------|-----------|--------|
| `ENABLE_VOICE_CHAT` | Chat de voz por proximidade | true |
| `VOICE_CHAT_MAX_VOLUME_DISTANCE` | Distância de volume máximo da voz | 3000.0 |
| `VOICE_CHAT_ZERO_VOLUME_DISTANCE` | Distância em que a voz deixa de ser ouvida | 15000.0 |
| `CHAT_POST_LIMIT_PER_MINUTE` | Limite de mensagens de chat por minuto | 30 |
| `IS_SHOW_JOIN_LEFT_MESSAGE` | Exibir mensagens de entrada/saída de jogadores | true |
| `GUILD_REJOIN_COOLDOWN_MINUTES` | Cooldown para reentrar em uma guilda (minutos) | 0 |
| `AUTO_TRANSFER_MASTER_CHECK_INTERVAL_SECONDS` | Intervalo de checagem para transferência automática de líder | 3600.0 |
| `AUTO_TRANSFER_MASTER_THRESHOLD_DAYS` | Dias de inatividade do líder para transferência automática | 14 |
| `MAX_GUILDS_PER_FRAME` | Guildas processadas por frame (performance) | 10 |

Consulte a [documentação da imagem Docker](https://github.com/thijsvanloef/palworld-server-docker) para todas as opções.

## Recursos do Servidor

Para sua VPS (2 cores, 8GB RAM):

- **Memória alocada:** 6GB (limite) / 4GB (reserva)
- **Jogadores recomendados:** 8-16
- **Disco:** ~20GB para o jogo + saves

## Portas

| Porta | Protocolo | Uso |
|-------|-----------|-----|
| 8211 | UDP | Conexão do jogo |
| 27015 | UDP | Query/Status |
| 25575 | TCP | RCON (interno) |

## Troubleshooting

### Servidor não inicia

```bash
# Ver logs detalhados
docker logs palworld-server

# Verificar uso de memória
docker stats palworld-server

# Reiniciar Docker
sudo systemctl restart docker
```

### Conexão recusada

1. Verifique se as portas estão abertas:
   ```bash
   sudo ufw status
   ```

2. Verifique se o container está rodando:
   ```bash
   docker ps
   ```

### Backup falha

```bash
# Verificar espaço em disco
df -h

# Testar conexão com Google Drive
rclone lsd gdrive:
```

## Licença

MIT
