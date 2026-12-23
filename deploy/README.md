# Running Velxio for a class (free)

This runs **only the Velxio simulator**: this fork's frontend (the `/lab` page and the "Examinus Lab" header) on top of the
published Velxio image, plus a free Cloudflare quick tunnel that gives it a public `https` address. Examinus itself
(the class site) is hosted separately and isn't part of this.

## What you need

- A computer that stays on during class, with Docker and Docker Compose.
- About 15 GB of free disk (the image is about 7 GB unpacked, plus the caches) and a few GB of RAM. These are estimates:
  Velxio's docs give no official sizing. Arduino and Pico labs run in the students' browsers and only compile on the
  server; **ESP32 labs run a real QEMU machine on the server for each student**, so plan for fewer simultaneous ESP32
  students than Arduino ones.
- Internet access (the first start downloads the Arduino tools; compiling needs nothing afterwards).

## Start

```bash
git clone https://github.com/ejluv143/velxio.git && cd velxio && git checkout feat/examinus-lab
docker compose -f deploy/docker-compose.yml up -d --build
```

The **first** start takes about 6 minutes while the Arduino tools download into the volumes; after that it starts in
seconds. The first ESP32 compile takes about 4 minutes (it builds the whole core); later ones are cached.

Find the public address:

```bash
docker compose -f deploy/docker-compose.yml logs tunnel | grep trycloudflare
```

It looks like `https://some-words.trycloudflare.com`. **It changes every time the tunnel container restarts.** Open it
once yourself to check the editor loads ("Examinus Lab" in the header).

## Connect it to Examinus

Set `LAB_SIMULATOR_URL` to that address (no path, no trailing slash) in Examinus's environment (on Vercel: Project
Settings → Environment Variables, then redeploy). Activities that carry a simulator project then show an **Open lab**
button. With a quick tunnel you'd repeat this whenever the address changes; a fixed address needs a named tunnel (see the
comment in `docker-compose.yml`), which requires a domain.

## Stop, update, reset

```bash
docker compose -f deploy/docker-compose.yml down            # stop (keeps the caches)
git pull && docker compose -f deploy/docker-compose.yml up -d --build   # update
docker compose -f deploy/docker-compose.yml down -v         # stop AND delete the caches (the next start is slow again)
```

## Running it on Render instead (paid)

`render.yaml` at the root of this repository is a Render Blueprint for **Velxio only**: one web service that serves the
editor and the compile server together, built from `deploy/render/Dockerfile`. It gives a fixed `https://….onrender.com`
address (no tunnel, no computer to leave on).

1. In Render: **New → Blueprint**, connect your GitHub account, pick `ejluv143/velxio` and the `feat/examinus-lab` branch.
2. Choose the instance size and read the price before you confirm: **a paid instance with a disk is required** (the free
   plan has no disk, sleeps after 15 minutes idle and has 512 MB of RAM). The Blueprint's `plan: standard` and 10 GB disk are
   a starting point, not a measured need; see <https://render.com/pricing>. ESP32 labs run one emulator per student on the
   server, so a class on ESP32 needs a bigger instance than a class on Arduino or Pico.
3. After the first deploy, set the `FRONTEND_URL` environment variable to the service's own address
   (`https://<name>.onrender.com`), then redeploy. Put the same address in Examinus as `LAB_SIMULATOR_URL`.

How the disk is used: Render attaches one disk at one path (`/data`). Velxio keeps state in five folders, so
`deploy/render/render-entrypoint.sh` links them into `/data` when it is mounted. The first start downloads the Arduino
tools (about 6 minutes) and the first ESP32 compile takes about 4; both are kept on the disk afterwards.

Not verified (I couldn't deploy to Render from here):
- That Render ignores the image's `VOLUME` lines. If it doesn't, those folders stay Docker volumes (the script leaves them
  alone) and nothing persists across deploys.
- How long Render waits for the first start's health check (`/health`) before it calls the deploy failed. If the very
  first deploy times out, the tools may still be downloading: let it retry or redeploy once.
- That the chosen instance size is enough. Watch memory in the Render dashboard during a real class.
- `autoDeploy` is off on purpose: a push would restart the service in the middle of a class.

## Things to know

- **No sign-in.** Open-source Velxio has no accounts: anyone who has the address can use it and spend your computer's CPU
  compiling. Share the address only with your class, and stop the stack when class ends.
- **A quick tunnel is for testing and short classes.** It has no uptime promise. For something permanent use a named
  tunnel or a small server.
- **Licence.** Velxio is AGPLv3. This deployment is a modified version, so users must be able to get its source: the
  "Powered by Velxio" link in the header points to this fork for that reason. Keep the `LICENSE` files and notices. The
  author's licence page lists rebranding/white-labelling as a use that needs their commercial licence, so ask them before
  you offer this publicly.
- **Pinned base.** `deploy/Dockerfile` builds on `ghcr.io/davidmonterocrespo24/velxio:master`, which changes when upstream
  publishes. Pin a digest in that file once you have a version you've tested.
- **Not tried.** ESP32 emulation on ARM computers (the image has an arm64 build) and running behind a named tunnel.
