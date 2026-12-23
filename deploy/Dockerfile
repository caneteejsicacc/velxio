# Velxio for a classroom: the published Velxio image with THIS fork's frontend on top (adds the /lab route that opens
# a project from a link, and the "Examinus Lab" header). The backend (compilers, ESP32/QEMU) is the stock image's, so
# this build needs no QEMU licence key and takes minutes, not an hour.
#
# Build from the repository root:  docker build -f deploy/Dockerfile -t velxio-examinus .
# (deploy/docker-compose.yml does this for you.)

# ---- Stage 1: build this fork's frontend (same steps as Dockerfile.standalone) ----
FROM node:20 AS frontend-builder
WORKDIR /app
COPY frontend/ frontend/
COPY scripts/ scripts/
WORKDIR /app/frontend
# npm 11, as upstream does: npm 10 crashes resolving this tree from scratch.
RUN npm install -g npm@11 --no-audit --no-fund \
 && rm -f package-lock.json \
 && npm install --include=optional \
 && npm run build:docker

# ---- Stage 2: the stock image, with the frontend swapped ----
# Pin a digest here (docker buildx imagetools inspect <image>) to stop a new upstream image changing your build.
FROM ghcr.io/davidmonterocrespo24/velxio:master
RUN rm -rf /usr/share/nginx/html/*
COPY --from=frontend-builder /app/frontend/dist /usr/share/nginx/html
