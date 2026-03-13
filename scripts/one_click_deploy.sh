#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TARGET_DIR="/opt/vyibc-unified"

if [[ ! -f "$REPO_DIR/deploy/.env" ]]; then
  echo "[error] missing $REPO_DIR/deploy/.env (copy from .env.example and fill GEMINI_API_KEY)"
  exit 1
fi

mkdir -p "$TARGET_DIR"
rsync -a --delete --exclude '.git' "$REPO_DIR/" "$TARGET_DIR/"

# Keep 1001/1003 on host nginx, managed by this repo config.
cp "$TARGET_DIR/nginx/images.conf" /etc/nginx/conf.d/images.conf
nginx -t
systemctl enable --now nginx
systemctl reload nginx

# 1002 will be served by Docker container, so stop legacy host service if present.
if systemctl list-unit-files | grep -q '^image-api.service'; then
  if systemctl is-enabled image-api.service >/dev/null 2>&1 || systemctl is-active image-api.service >/dev/null 2>&1; then
    systemctl disable --now image-api.service
  fi
fi

cp "$TARGET_DIR/systemd/vyibc-stack.service" /etc/systemd/system/vyibc-stack.service
systemctl daemon-reload
systemctl enable --now vyibc-stack.service

set -a
source "$TARGET_DIR/deploy/.env"
set +a

"$TARGET_DIR/scripts/register_domains.sh"

echo "[done] stack deployed and tunnel domains registered"
