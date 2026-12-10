# medusa (Navidrome + Tailscale Funnel)

## What This Repo Is

`medusa` is a self-hosted **Navidrome** music streaming server with optional **Tailscale Funnel** HTTPS exposure and two installation modes:
1. **Standalone mode (`./install.sh`)**: Runs Navidrome independently on an isolated `medusa_net` Docker bridge network (automatically installing Docker/Compose and starting the daemon if needed).
2. **Parent integration mode (`./install-parent.sh`)**: Invoked by [`my-home-server`](https://github.com/christopher-strings-justine/my-home-server) to attach Navidrome to the shared `homelab_net` network and register its mount paths & settings redirect in Homepage.

Works on Linux from **`bash`, `zsh`, or `fish`** (`#!/usr/bin/env bash`).

---

## How to Install

### Option A: Standalone (Only Navidrome)

```sh
git clone https://github.com/christopher-strings-justine/medusa.git
cd medusa
./install.sh
```

Or non-interactively:

```sh
./install.sh --non-interactive --music-dir "/mnt/music" --playlists-dir "/mnt/playlists"
```

### Option B: With `my-home-server` (Parent Control Center)

Run `./install.sh` inside `my-home-server` to clone and wire `medusa` automatically.

---

## What to Enter at Each Prompt

Port (`4533`), `PUID`, and `PGID` are detected/defaulted automatically (override anytime via `--port`, `--puid`, `--pgid`).

### Standalone Installer (`./install.sh`)

| Prompt | Default | What to Enter |
|---|---|---|
| `Music library directory or mount path [default: ./music]` | `./music` | Path to your mounted music library/drive. |
| `Playlists directory path [default: ./playlists]` | `./playlists` | Path to `.m3u` / `.nsp` playlist files. |
| `Expose Navidrome via Tailscale Funnel? [Y/n]` | `Y` | Press `Enter` (`Y`) to expose over `tailscale funnel --bg 4533`, or `n` for local-only access. |

### Parent Installer (`./install-parent.sh`)

Asks only for `Music library directory or mount path [default: ./music]` and `Playlists directory path [default: ./playlists]`.

---

## Essential Commands & Verification

```sh
docker compose logs -f navidrome
docker compose down
./tests/test_install.sh
```

---

## Advanced Configuration (`advanced.conf`)

On first run, `advanced.conf.example` is copied to `advanced.conf` (git-ignored). Uncomment settings in `advanced.conf` to override `PORT` (`4533`), `BIND_IP`, `PUID`, `PGID`, `MUSIC_DIR`, or `PLAYLISTS_DIR`, then re-run `./install.sh` or `./install-parent.sh`. See [advanced.conf.example](./advanced.conf.example) for details.
