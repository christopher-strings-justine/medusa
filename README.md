# medusa (Navidrome + Tailscale Funnel)

## What This Repo Is

`medusa` is a self-hosted **Navidrome** music streaming server with optional **Tailscale Funnel** HTTPS exposure and two installation modes:
1. **Standalone mode (`./install.sh`)**: Runs Navidrome independently on an isolated `medusa_net` Docker bridge network, binds to `127.0.0.1:4533` (ideal for Tailscale Funnel), and asks you individually for every option.
2. **Parent integration mode (`./install-parent.sh`)**: Invoked by [`my-home-server`](https://github.com/christopher-strings-justine/my-home-server) (or manually) to attach Navidrome minimally to the shared `homelab_net` network and emit a `.manifest` for the control-center dashboard.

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
./install.sh --non-interactive --music-dir "/mnt/music" --playlists-dir "/mnt/playlists" --port 4533 --puid 1000 --pgid 1000
```

### Option B: With `my-home-server` (Parent Control Center)

Run `./install.sh` inside `my-home-server` to clone and wire `medusa` automatically. For manual parent integration:

```sh
./install-parent.sh --music-dir "/mnt/music" --playlists-dir "/mnt/playlists"
docker compose -f docker-compose.yml -f compose.parent.yml up -d
```

---

## What to Enter at Each Prompt

### Standalone Installer (`./install.sh`)

| Prompt | Default | What to Enter |
|---|---|---|
| `Music library directory or mount path` | `./music` | Path to your mounted music drive/folder (mounted read-only at `/music`). |
| `Playlists directory path` | `./playlists` | Path to `.m3u` or `.nsp` smart playlist files (mounted read-only at `/playlists`). |
| `Directory '...' does not exist. Create it?` | `Y` | `Y` to create the folder, or `n` if you mistyped an existing disk mount path. |
| `Navidrome host port` | `4533` | Press `Enter` for `4533`, or choose another free port. |
| `PUID` | Current UID | Press `Enter` to match your Linux user permissions. |
| `PGID` | Current GID | Press `Enter` to match your Linux group permissions. |
| `Expose Navidrome via Tailscale Funnel?` | `n` | `y` to run `tailscale funnel --bg <port>` for public HTTPS access (requires Tailscale logged in); `n` for local-only access. |

### Parent Installer (`./install-parent.sh`)

When run by `my-home-server`, `PUID`/`PGID` are inherited from the parent, so it asks only for:

| Prompt | Default | What to Enter |
|---|---|---|
| `Music library directory or mount path` | `./music` | Path to your music drive (also monitored on Homepage's storage health widget). |
| `Playlists directory path` | `./playlists` | Path to your playlists directory. |
| `Navidrome host port` | `4533` | Press `Enter` for `4533`. |

---

## Essential Commands & Verification

```sh
# Docker logs & quick scan reminder: trigger Quick Scan in Navidrome Settings after adding playlists
docker compose logs -f navidrome
docker compose down

# Optional MusicBrainz Picard tagging
picard ./music/

# Automated tests
./tests/test_install.sh
```
