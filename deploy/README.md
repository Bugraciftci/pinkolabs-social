# Deploying Pinko Social

One server runs everything: the app, Postgres, Redis, Temporal and Caddy
(automatic HTTPS). Billing is off without Stripe keys, so every workspace gets
every feature.

## Oracle Cloud Always Free (no monthly cost)

1. Create an Oracle Cloud account (a card is needed for identity checks; Always
   Free resources are not charged).
2. Create a Compute instance: image **Ubuntu 24.04**, shape **VM.Standard.A1.Flex**
   with 4 OCPU and 24 GB, and paste `oracle-cloud-init.sh` under
   *Advanced options → Initialization script*.
3. In the instance's subnet *Security List*, add ingress rules for TCP **80** and
   **443** from `0.0.0.0/0`.
4. In Cloudflare DNS, add `A app → <instance public IP>`, **DNS only** (grey cloud)
   so Caddy can get the certificate.
5. Wait about 20–30 minutes for the first build, then open https://app.pinkolabs.com.

Update later: `cd /opt/pinko-social && git pull && cd deploy && docker compose up -d --build`.

## Any other server

Docker and ports 80/443 are all it needs: copy `.env.example` to `.env`, fill it
in, and run `docker compose up -d --build` in this folder.
