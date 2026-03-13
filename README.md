# VYIBC Unified Stack

Production-ready bootstrap for exposing local services on public domains.

This project integrates:

- `1001` static service (Nginx on host)
- `1002` image/document API (Docker)
- `1003` static service (Nginx on host)
- tunnel agent auto-registration and domain binding
- systemd auto-start and auto-restart

## What this repo provides

- `image-api/`: Flask API (`/health`, generation, document-to-page)
- `nginx/images.conf`: static host config for ports `1001` and `1003`
- `docker-compose.yml`: container stack for `1002`
- `systemd/vyibc-stack.service`: boot-time compose startup
- `scripts/register_domains.sh`: register domains + bind hostnames + start agent services
- `scripts/one_click_deploy.sh`: one-command deployment

## Prerequisites

- Linux server with `systemd`
- Docker + Docker Compose
- Nginx installed on host
- `curl`, `python3`
- Public network access to `https://domain.vyibc.com/api`

## Quick start

```bash
git clone https://github.com/divanoo65/vyibc-unified-stack.git
cd vyibc-unified-stack
cp deploy/.env.example deploy/.env
```

Edit `deploy/.env`:

- `GEMINI_API_KEY` (required)
- `PUBLIC_BASE` (default: `https://images.vyibc.com`)
- optional: `USER_ID`, `BASE_DOMAIN`, `DOMAIN_API_BASE`

Deploy:

```bash
bash scripts/one_click_deploy.sh
```

After deployment:

- `vyibc-stack.service` is enabled for boot auto-start
- tunnel services are enabled with `Restart=always`

## Default fixed hostnames

- `skill.vyibc.com -> 1001`
- `skills.vyibc.com -> 1001`
- `images.vyibc.com -> 1002`
- `resource.vyibc.com -> 1002`

## Operations

```bash
systemctl status vyibc-stack.service
systemctl status tunnel-skill.service tunnel-skills.service tunnel-images.service tunnel-resource.service
docker compose --env-file /opt/vyibc-unified/deploy/.env -f /opt/vyibc-unified/docker-compose.yml ps
```

## Troubleshooting

- Hostname bind `409 conflict`: hostname is already occupied by another tunnel.
- Public URL returns `404` right after bind: usually route sync delay; retry in a few seconds.
- Port bind error: check whether another process already listens on `1001/1002/1003`.

## Security notes

- Do not commit secrets (API keys, PAT, tokens).
- `deploy/.env` is local runtime config and should stay private.
