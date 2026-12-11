#!/usr/bin/env bash
# One-time preparation of a fresh Ubuntu 22.04/24.04 VPS. Run as root (or with sudo) ON THE VPS.
# Installs Docker from Docker's apt repository, opens only SSH/80/443, and enables fail2ban,
# unattended security upgrades and a 2 GB swap file. It does NOT change SSH settings; see README step 2.
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo $0" >&2; exit 1; }
. /etc/os-release
[ "$ID" = ubuntu ] || { echo "Tested on Ubuntu only (found $ID)." >&2; exit 1; }

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get -y upgrade
apt-get install -y ca-certificates curl git gnupg ufw fail2ban unattended-upgrades rsync

# Docker Engine + compose plugin from the official apt repository
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${VERSION_CODENAME} stable" \
  > /etc/apt/sources.list.d/docker.list
apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
systemctl enable --now docker

# Firewall: SSH + HTTP/HTTPS only. Docker-published ports are only 80/443 (Caddy).
ufw allow OpenSSH
ufw allow 80/tcp
ufw allow 443/tcp
ufw allow 443/udp
ufw --force enable

systemctl enable --now fail2ban
dpkg-reconfigure -f noninteractive unattended-upgrades

if ! swapon --show | grep -q .; then
  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

# Owned by the sudo user who will run the stack (backup.sh runs as that user, not as root).
OWNER="${SUDO_USER:-root}"
install -d -m 700 -o "$OWNER" -g "$OWNER" /var/backups/vynor
docker --version && docker compose version
echo "VPS ready. Next: clone the repository to /opt/vynor and follow README \"Get the kit\"."
