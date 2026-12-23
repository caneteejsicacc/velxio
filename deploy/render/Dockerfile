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
CMD ["/app/render-entrypoint.sh"]
