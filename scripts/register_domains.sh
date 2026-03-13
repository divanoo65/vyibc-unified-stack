#!/usr/bin/env bash
set -euo pipefail

DOMAIN_API_BASE="${DOMAIN_API_BASE:-https://domain.vyibc.com/api}"
USER_ID="${USER_ID:-1001}"
BASE_DOMAIN="${BASE_DOMAIN:-vyibc.com}"
AGENT_BIN="${AGENT_BIN:-/root/.tunneling/bin/agent}"
AGENT_SERVER="${AGENT_SERVER:-ws://152.32.214.95/connect}"
ROUTE_SYNC_URL="${ROUTE_SYNC_URL:-http://152.32.214.95/_tunnel/agent/routes}"

SERVICES=(
  "skill:1001:skill.vyibc.com:17101"
  "skills:1001:skills.vyibc.com:17102"
  "images:1002:images.vyibc.com:17103"
  "resource:1002:resource.vyibc.com:17104"
)

mkdir -p "$(dirname "$AGENT_BIN")"
if [[ ! -x "$AGENT_BIN" ]]; then
  curl -fsSL -o "$AGENT_BIN" "https://github.com/ChangfengHU/tunneling/releases/latest/download/agent-linux-amd64"
  chmod +x "$AGENT_BIN"
fi

for entry in "${SERVICES[@]}"; do
  IFS=':' read -r project port hostname admin_port <<< "$entry"

  reg_payload=$(python3 - <<PY
import json
print(json.dumps({
  "user_id": "${USER_ID}",
  "project": "${project}",
  "target": "127.0.0.1:${port}",
  "base_domain": "${BASE_DOMAIN}"
}))
PY
)

  reg_resp=$(curl -fsSL -X POST "${DOMAIN_API_BASE}/sessions/register" -H 'Content-Type: application/json' -d "$reg_payload")
  tunnel_id=$(python3 -c 'import json,sys; print(json.load(sys.stdin)["tunnel"]["id"])' <<< "$reg_resp")
  tunnel_token=$(python3 -c 'import json,sys; print(json.load(sys.stdin)["tunnel"]["token"])' <<< "$reg_resp")
  auto_url=$(python3 -c 'import json,sys; print(json.load(sys.stdin)["public_url"])' <<< "$reg_resp")

  route_payload=$(python3 - <<PY
import json
print(json.dumps({
  "tunnel_id": "${tunnel_id}",
  "hostname": "${hostname}",
  "target": "127.0.0.1:${port}",
  "enabled": True
}))
PY
)

  route_tmp=$(mktemp)
  route_code=$(curl -sS -o "$route_tmp" -w '%{http_code}' -X POST "${DOMAIN_API_BASE}/routes" -H 'Content-Type: application/json' -d "$route_payload")
  route_body=$(cat "$route_tmp")
  rm -f "$route_tmp"

  if [[ "$route_code" != "200" && "$route_code" != "201" ]]; then
    if [[ "$route_code" == "409" ]]; then
      echo "[warn] ${hostname} already bound elsewhere; keeping auto url ${auto_url}"
    else
      echo "[error] route bind failed for ${hostname}, status=${route_code}, body=${route_body}"
      exit 1
    fi
  fi

  unit_name="tunnel-${project}.service"
  unit_path="/etc/systemd/system/${unit_name}"
  cat > "$unit_path" <<UNIT
[Unit]
Description=Tunnel Agent for ${project}
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
Restart=always
RestartSec=5
ExecStart=${AGENT_BIN} -server ${AGENT_SERVER} -token ${tunnel_token} -route-sync-url ${ROUTE_SYNC_URL} -tunnel-id ${tunnel_id} -tunnel-token ${tunnel_token} -admin-addr 127.0.0.1:${admin_port}

[Install]
WantedBy=multi-user.target
UNIT

  systemctl daemon-reload
  systemctl enable --now "$unit_name"

  final_url="https://${hostname}"
  echo "[ok] ${project} port=${port} final=${final_url} auto=${auto_url}"
done
