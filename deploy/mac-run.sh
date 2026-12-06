#!/bin/bash
# Runs Pinko Social on a Mac (Apple Silicon) and publishes it through a
# Cloudflare Tunnel. Needs ~/Desktop/pinko-social.env with TUNNEL_TOKEN=...
# Usage: curl -fsSL https://raw.githubusercontent.com/Bugraciftci/pinkolabs-social/rebrand/pinko-social/deploy/mac-run.sh | bash
set -euo pipefail
BRANCH="${BRANCH:-rebrand/pinko-social}"
DIR="${DIR:-$HOME/pinko-social}"
SECRETS="${SECRETS:-$HOME/Desktop/pinko-social.env}"

command -v brew >/dev/null || { echo "Homebrew is needed: https://brew.sh"; exit 1; }
for p in colima docker docker-compose; do command -v $p >/dev/null || brew install $p; done
mkdir -p ~/.docker/cli-plugins
[ -e ~/.docker/cli-plugins/docker-compose ] || ln -sf "$(brew --prefix)/opt/docker-compose/bin/docker-compose" ~/.docker/cli-plugins/docker-compose
colima status >/dev/null 2>&1 || colima start --cpu 4 --memory 8 --disk 60

if [ -d "$DIR/.git" ]; then git -C "$DIR" fetch -q origin "$BRANCH" && git -C "$DIR" checkout -q -B "$BRANCH" "origin/$BRANCH"
else git clone -q --depth 1 --branch "$BRANCH" https://github.com/Bugraciftci/pinkolabs-social.git "$DIR"; fi
cd "$DIR/deploy"
if [ ! -f .env ]; then
  cp .env.example .env
  sed -i '' "s|^POSTGRES_PASSWORD=.*|POSTGRES_PASSWORD=$(openssl rand -hex 24)|" .env
  sed -i '' "s|^JWT_SECRET=.*|JWT_SECRET=$(openssl rand -hex 32)|" .env
fi
if [ -f "$SECRETS" ]; then
  while IFS='=' read -r k v; do
    [ -z "$k" ] && continue; case "$k" in \#*) continue;; esac
    grep -q "^$k=" .env && sed -i '' "s|^$k=.*|$k=$v|" .env || echo "$k=$v" >> .env
  done < "$SECRETS"
fi
chmod 600 .env
grep -q '^TUNNEL_TOKEN=.\+' .env || { echo "TUNNEL_TOKEN missing in $SECRETS"; exit 1; }
echo "Building and starting (first time ~20-30 min)..."
docker compose --profile tunnel up -d --build
echo "Done. Open https://$(grep ^DOMAIN= .env | cut -d= -f2) in a few minutes."
