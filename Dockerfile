FROM alpine:3.22

ARG TOOL_VERSION=2026.8.1
ARG RUNTIME_VERSION=26.7.28

RUN apk add --no-cache \
    ca-certificates \
    curl \
    unzip

RUN set -eux; \
    ARCH="$(uname -m)"; \
    case "${ARCH}" in \
        x86_64) \
            RUNTIME_ARCH="64"; \
            TOOL_ARCH="amd64" \
            ;; \
        aarch64|arm64) \
            RUNTIME_ARCH="arm64-v8a"; \
            TOOL_ARCH="arm64" \
            ;; \
        *) \
            echo "Unsupported architecture: ${ARCH}"; \
            exit 1 \
            ;; \
    esac; \
    curl -fL \
      "https://github.com/XTLS/Xray-core/releases/download/v${RUNTIME_VERSION}/Xray-linux-${RUNTIME_ARCH}.zip" \
      -o /tmp/runtime.zip; \
    unzip -j /tmp/runtime.zip xray -d /usr/local/bin/; \
    mv /usr/local/bin/xray /usr/local/bin/rt-core; \
    chmod +x /usr/local/bin/rt-core; \
    rm -f /tmp/runtime.zip; \
    curl -fL \
      "https://github.com/cloudflare/cloudflared/releases/download/${TOOL_VERSION}/cloudflared-linux-${TOOL_ARCH}" \
      -o /usr/local/bin/cloudflared; \
    chmod +x /usr/local/bin/cloudflared

COPY start.sh /start.sh
COPY config.json /etc/rt/config.json

RUN chmod +x /start.sh

ENV PORT=8080
ENV WS_PATH=/ws
ENV RT_PORT=8001
ENV METRICS_PORT=3000

EXPOSE 8080

CMD ["/start.sh"]