#!/bin/bash
# Paste this as the "cloud-init script" when creating an Oracle Cloud
# Always Free Ampere A1 instance (Ubuntu 24.04). It installs Docker, opens
# ports 80/443 in the VM firewall, and starts Pinko Social.
# Progress: sudo tail -f /var/log/pinko-setup.log
set -euxo pipefail
exec > /var/log/pinko-setup.log 2>&1

DOMAIN="${DOMAIN:-app.pinkolabs.com}"
REPO="https://github.com/Bugraciftci/pinkolabs-social.git"
BRANCH="${BRANCH:-main}"

# Oracle's Ubuntu images reject inbound traffic in iptables by default
iptables -I INPUT 6 -m state --state NEW -p tcp --dport 80 -j ACCEPT
iptables -I INPUT 6 -m state --state NEW -p tcp --dport 443 -j ACCEPT
netfilter-persistent save || true

# The build needs more memory headroom than a fresh VM has free
fallocate -l 4G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
echo '/swapfile none swap sw 0 0' >> /etc/fstab

curl -fsSL https://get.docker.com | sh

git clone --depth 1 --branch "$BRANCH" "$REPO" /opt/pinko-social
cd /opt/pinko-social/deploy
cp .env.example .env
sed -i "s|^DOMAIN=.*|DOMAIN=${DOMAIN}|" .env
sed -i "s|^POSTGRES_PASSWORD=.*|POSTGRES_PASSWORD=$(openssl rand -hex 24)|" .env
sed -i "s|^JWT_SECRET=.*|JWT_SECRET=$(openssl rand -hex 32)|" .env
chmod 600 .env

docker compose --profile server up -d --build
echo "Pinko Social is starting on https://${DOMAIN}"
