FROM debian:bookworm-slim AS godot
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl unzip \
    && rm -rf /var/lib/apt/lists/*
RUN --mount=type=secret,id=local_ca \
    if [ -r /run/secrets/local_ca ]; then export CURL_CA_BUNDLE=/run/secrets/local_ca; fi \
    && curl -fsSL --retry 3 \
      https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip \
      -o /tmp/godot.zip \
    && echo 'cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4  /tmp/godot.zip' | sha256sum -c - \
    && unzip -p /tmp/godot.zip Godot_v4.7.2-stable_linux.x86_64 > /usr/local/bin/godot \
    && chmod +x /usr/local/bin/godot

FROM caddy:2.10-alpine AS caddy
# Copy into a new inode without the image's low-port file capability.
RUN cat /usr/bin/caddy > /caddy-unprivileged && chmod 0755 /caddy-unprivileged

FROM debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends libfontconfig1 \
    && rm -rf /var/lib/apt/lists/*
COPY --from=godot /usr/local/bin/godot /usr/local/bin/godot
COPY --from=caddy /caddy-unprivileged /usr/local/bin/caddy
ENV XDG_DATA_HOME=/tmp/stonecourt-data XDG_CONFIG_HOME=/tmp/stonecourt-config XDG_CACHE_HOME=/tmp/stonecourt-cache
WORKDIR /app
COPY --chown=10001:10001 game /app/game
COPY --chown=10001:10001 dist /app/dist
COPY --chown=10001:10001 deploy/hosted.js /app/dist/hosted.js
COPY --chown=10001:10001 deploy/Caddyfile deploy/start.sh /app/deploy/
USER 10001:10001
RUN godot --headless --editor --path /app/game --import --quit
EXPOSE 10000
CMD ["bash", "/app/deploy/start.sh"]
