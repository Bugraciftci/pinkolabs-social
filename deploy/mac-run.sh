#!/bin/bash
# Runs Pinko Social on a Mac (Apple Silicon) and publishes it on
# https://app.pinkolabs.com through a free Cloudflare Tunnel.
# Usage: curl -fsSL https://raw.githubusercontent.com/Bugraciftci/pinkolabs-social/rebrand/pinko-social/deploy/mac-run.sh | bash
set -euo pipefail
# When piped into bash, Homebrew would read the rest of this script from stdin:
# save a copy and re-run it from the file instead.
if [ ! -f "${BASH_SOURCE[0]:-}" ]; then
  curl -fsSL https://raw.githubusercontent.com/Bugraciftci/pinkolabs-social/rebrand/pinko-social/deploy/mac-run.sh -o /tmp/mac-run.sh
  exec bash /tmp/mac-run.sh </dev/tty
fi
BRANCH="${BRANCH:-rebrand/pinko-social}"
DIR="${DIR:-$HOME/pinko-social}"
HOST="${HOST:-app.pinkolabs.com}"
SECRETS="${SECRETS:-$HOME/Desktop/pinko-social.env}"   # optional extra keys (YOUTUBE_CLIENT_ID=...)

command -v brew >/dev/null || { echo "Homebrew is needed: https://brew.sh"; exit 1; }
for p in colima docker docker-compose cloudflared; do command -v $p >/dev/null || brew install $p; done
mkdir -p ~/.docker/cli-plugins
[ -e ~/.docker/cli-plugins/docker-compose ] || ln -sf "$(brew --prefix)/opt/docker-compose/bin/docker-compose" ~/.docker/cli-plugins/docker-compose
# Use the default colima VM, whatever docker context was selected before
SOCK="$HOME/.colima/default/docker.sock"
START="colima start --cpu 4 --memory 8 --disk 60 --dns 1.1.1.1 --dns 8.8.8.8"
[ -S "$SOCK" ] || $START
# The VM must resolve registry-1.docker.io, else restart it with public DNS
colima ssh -- getent hosts registry-1.docker.io >/dev/null 2>&1 || { colima stop || true; $START; }
export DOCKER_HOST="unix://$SOCK"
docker info >/dev/null
echo "Docker VM: $(docker info --format '{{.NCPU}} CPU, {{.MemTotal}} bytes RAM')"

if [ -d "$DIR/.git" ]; then git -C "$DIR" fetch -q origin "$BRANCH" && git -C "$DIR" checkout -q -B "$BRANCH" "origin/$BRANCH"
else git clone -q --depth 1 --branch "$BRANCH" https://github.com/Bugraciftci/pinkolabs-social.git "$DIR"; fi
cd "$DIR/deploy"
if [ ! -f .env ]; then
  cp .env.example .env
  sed -i '' "s|^DOMAIN=.*|DOMAIN=$HOST|" .env
  sed -i '' "s|^POSTGRES_PASSWORD=.*|POSTGRES_PASSWORD=$(openssl rand -hex 24)|" .env
  sed -i '' "s|^JWT_SECRET=.*|JWT_SECRET=$(openssl rand -hex 32)|" .env
fi
if [ -f "$SECRETS" ]; then
  while IFS='=' read -r k v; do
    [ -z "$k" ] && continue; case "$k" in \#*) continue;; esac
    if grep -q "^$k=" .env; then sed -i '' "s|^$k=.*|$k=$v|" .env; else echo "$k=$v" >> .env; fi
  done < "$SECRETS"
fi
chmod 600 .env
printf "services:\n  app:\n    ports:\n      - '127.0.0.1:5000:5000'\n" > docker-compose.override.yml

# Cloudflare Tunnel (first run opens a browser: pick pinkolabs.com and authorize)
[ -f ~/.cloudflared/cert.pem ] || cloudflared tunnel login
cloudflared tunnel list 2>/dev/null | grep -q ' pinko-social ' || cloudflared tunnel create pinko-social
cloudflared tunnel route dns --overwrite-dns pinko-social "$HOST"
pkill -f 'cloudflared tunnel run' || true
nohup cloudflared tunnel run --url http://localhost:5000 pinko-social > "$DIR/tunnel.log" 2>&1 &

echo "Building and starting (first time ~20-30 min)..."
docker compose up -d --build
echo "Done. Open https://$HOST in a few minutes. Tunnel log: $DIR/tunnel.log"
