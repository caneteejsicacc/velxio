# Velxio on Render: the published Velxio image + this fork's frontend (the /lab page) + a startup wrapper that puts the
# five folders Velxio keeps state in onto ONE disk (Render attaches a single disk, at a single mount path).
# Build context = the repository root (render.yaml sets it).

# ---- Stage 1: this fork's frontend (same steps as Dockerfile.standalone) ----
FROM node:20 AS frontend-builder
WORKDIR /app
COPY frontend/ frontend/
COPY scripts/ scripts/
WORKDIR /app/frontend
RUN npm install -g npm@11 --no-audit --no-fund \
 && rm -f package-lock.json \
 && npm install --include=optional \
 && npm run build:docker

# ---- Stage 2: the stock image, frontend swapped, wrapper added ----
FROM ghcr.io/davidmonterocrespo24/velxio:master
RUN rm -rf /usr/share/nginx/html/*
COPY --from=frontend-builder /app/frontend/dist /usr/share/nginx/html
COPY deploy/render/render-entrypoint.sh /app/render-entrypoint.sh
RUN sed -i 's/\r$//' /app/render-entrypoint.sh && chmod +x /app/render-entrypoint.sh
# Download the Arduino tools while building, not at every start: without a disk (Render's free plan) a woken service
# would otherwise fetch them again before it opens its port. Same setup as Velxio's /app/entrypoint.sh, which finds the
# config and cores in place and moves on. ESP32 uses the image's ESP-IDF, so no core is needed for it.
RUN set -e; arduino-cli config init; \
    for url in \
      https://github.com/earlephilhower/arduino-pico/releases/download/global/package_rp2040_index.json \
      https://raw.githubusercontent.com/espressif/arduino-esp32/gh-pages/package_esp32_index.json \
      http://drazzy.com/package_drazzy.com_index.json; do \
      arduino-cli config add board_manager.additional_urls "$url"; \
    done; \
    cp -n /opt/arduino15-seed/package_*.json /root/.arduino15/ 2>/dev/null || true; \
    arduino-cli core update-index; \
    arduino-cli core install arduino:avr; \
    arduino-cli core install rp2040:rp2040; \
    arduino-cli core install ATTinyCore:avr@1.4.1; \
    rm -rf /root/.arduino15/staging
CMD ["/app/render-entrypoint.sh"]
