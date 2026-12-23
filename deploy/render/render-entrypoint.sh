#!/bin/bash
# Runs before Velxio's own /app/entrypoint.sh. When a persistent disk is mounted (RENDER_DISK_PATH, default /data) the
# folders Velxio keeps state in are replaced by symlinks into it, so the Arduino tools and the compile caches survive
# restarts and deploys. Without a disk everything still works; it just starts from scratch each time (about 6 minutes
# for the tool download, and the first ESP32 compile builds the whole core).
#
# A folder that is already a mount point (Docker turns the image's VOLUME folders into anonymous volumes when you run it
# yourself) can't be replaced by a link; it is left alone and keeps working as a Docker volume.
set -e
DISK="${RENDER_DISK_PATH:-/data}"

is_mount() { grep -q " $1 " /proc/mounts 2>/dev/null; }

link_into_disk() { # <folder in the image> <name on the disk>
  local target="$1" name="$2"
  if [ -L "$target" ]; then return 0; fi
  if is_mount "$target"; then
    echo "  $target is a mount point: leaving it as it is"
    return 0
  fi
  # Never remove the image's folder unless the disk copy can really be used.
  if ! mkdir -p "$DISK/$name" 2>/dev/null || [ ! -w "$DISK/$name" ]; then
    echo "  cannot write to $DISK/$name: leaving $target as it is"
    return 0
  fi
  # First run: keep what the image put there (e.g. the seeded board indexes) when the disk copy is still empty.
  if [ -d "$target" ] && [ -z "$(ls -A "$DISK/$name" 2>/dev/null)" ]; then
    cp -a "$target/." "$DISK/$name/" || { echo "  could not copy $target to the disk: leaving it as it is"; return 0; }
  fi
  rm -rf "$target"
  mkdir -p "$(dirname "$target")"
  ln -s "$DISK/$name" "$target"
  echo "  $target -> $DISK/$name"
}

link_all() {
  link_into_disk /app/data data
  link_into_disk /root/.arduino15 arduino15
  link_into_disk /root/Arduino arduino-user-libs
  link_into_disk /var/cache/ccache ccache
  link_into_disk /var/lib/velxio-build build
}

# With LAB_LINK_SECRET set, the lab only opens through a signed link from the class site: a small nginx server takes
# port 80, checks the signature (then a cookie carrying it) and passes requests on to Velxio's own server, moved to
# 127.0.0.1:8080. A link is /open/lab?e=<unix expiry>&s=<base64url md5 of "<expiry> <secret>">. Without the variable
# nothing changes and the lab is open to anyone who has the address.
gate_lab() {
  local conf=/etc/nginx/conf.d
  if ! [[ "$LAB_LINK_SECRET" =~ ^[A-Za-z0-9_-]{32,}$ ]]; then
    echo "LAB_LINK_SECRET must be at least 32 letters, digits, - or _" >&2
    exit 1
  fi
  sed -i -e 's/listen 80 default_server;/listen 127.0.0.1:8080 default_server;/' -e '/listen \[::\]:80 default_server;/d' "$conf/default.conf"
  # Never start open by mistake: the move above must have happened.
  grep -q 'listen 127.0.0.1:8080' "$conf/default.conf" || { echo "could not move Velxio's server off port 80" >&2; exit 1; }
  sed "s/__SECRET__/$LAB_LINK_SECRET/g" > "$conf/lab-gate.conf" <<'NGINX'
map $http_upgrade $lab_connection { default upgrade; '' close; }

server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;
    absolute_redirect off;
    client_max_body_size 0;
    default_type text/html;

    location = /health { proxy_pass http://127.0.0.1:8080; }

    location ~ ^/open/(lab|editor)$ {
        set $lab_page $1;
        secure_link $arg_s,$arg_e;
        secure_link_md5 "$secure_link_expires __SECRET__";
        if ($secure_link != "1") { return 403 "<h1>This lab link has expired</h1><p>Open the lab from your class page again.</p>"; }
        add_header Set-Cookie "lab_e=$arg_e; Path=/; Max-Age=21600; HttpOnly; Secure; SameSite=Lax";
        add_header Set-Cookie "lab_s=$arg_s; Path=/; Max-Age=21600; HttpOnly; Secure; SameSite=Lax";
        add_header Cache-Control "no-store";
        return 302 /$lab_page;
    }

    location / {
        secure_link $cookie_lab_s,$cookie_lab_e;
        secure_link_md5 "$secure_link_expires __SECRET__";
        if ($secure_link != "1") { return 403 "<h1>Examinus Lab</h1><p>Open the lab from your class page in Examinus.</p>"; }
        proxy_pass http://127.0.0.1:8080;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $lab_connection;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_read_timeout 86400s;
        proxy_send_timeout 86400s;
    }
}
NGINX
  echo "Signed links required to open the lab"
}

# `source` this file to test the functions; run it to start Velxio.
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  if is_mount "$DISK"; then
    echo "Persistent disk found at $DISK: keeping Velxio's tools and caches on it"
    link_all
  else
    echo "No persistent disk at $DISK: tools and caches will not survive a restart"
  fi
  if [ -n "$LAB_LINK_SECRET" ]; then gate_lab; fi
  exec /app/entrypoint.sh
fi
