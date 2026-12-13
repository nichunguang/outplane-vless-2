#!/bin/sh
set -eu

HEALTH_PORT="${PORT:-8080}"
ENGINE_PORT="${ENGINE_PORT:-8001}"
METRICS_PORT="${METRICS_PORT:-3000}"
UUID="${UUID:-ff54e22b-399c-4210-864e-ee95c1a6a774}"
WS_PATH="${WS_PATH:-/ws}"
ARGO_AUTH="${ARGO_AUTH:-}"

# Patch config.json with runtime values
sed -i "s/\"uuid\": \"__UUID__\"/\"uuid\": \"${UUID}\"/" /etc/engine/config.json
sed -i "s/\"path\": \"__WS_PATH__\"/\"path\": \"${WS_PATH}\"/" /etc/engine/config.json
sed -i "s/\"port\": __ENGINE_PORT__/\"port\": ${ENGINE_PORT}/" /etc/engine/config.json

# Start engine in background
/usr/local/bin/xray run -c /etc/engine/config.json &
ENGINE_PID=$!

# Start cloudflared tunnel if ARGO_AUTH is provided
if [ -n "${ARGO_AUTH}" ]; then
    /usr/local/bin/cloudflared tunnel --no-autoupdate run --token "${ARGO_AUTH}" &
    TUNNEL_PID=$!
else
    TUNNEL_PID=""
fi

# Simple health endpoint on HEALTH_PORT
# Returns 200 with uptime info
start_health_server() {
    while true; do
        echo -e "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n\r\n{\"status\":\"ok\",\"uptime\":$(cat /proc/uptime | cut -d' ' -f1)}" | nc -l -p ${HEALTH_PORT} -q 1 2>/dev/null || true
    done
}

# Use a simple TCP proxy as health check endpoint
# (nc -l only handles one connection, so we loop)
start_health_server &
HEALTH_PID=$!

cleanup() {
    kill ${ENGINE_PID} 2>/dev/null || true
    if [ -n "${TUNNEL_PID}" ]; then
        kill ${TUNNEL_PID} 2>/dev/null || true
    fi
    kill ${HEALTH_PID} 2>/dev/null || true
    wait
}

trap cleanup EXIT INT TERM

# Wait for any process to exit
wait -n ${ENGINE_PID} ${HEALTH_PID} ${TUNNEL_PID} 2>/dev/null || wait