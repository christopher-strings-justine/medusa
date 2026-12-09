# Navidrome, Tailscale Funnel & Picard Music Stack

A self-hosted streaming media setup powered by **Navidrome**, **Docker Compose**, and optional **Tailscale Funnel**.

---

## Quick Start

### Standalone Mode

Run the interactive standalone installer (works from `bash`, `zsh`, or `fish`):

```sh
./install.sh
```

Or run non-interactively with explicit options:

```sh
./install.sh --non-interactive --music-dir "/path/to/music" --playlists-dir "/path/to/playlists" --port 4533 --puid 1000 --pgid 1000
```

You can also copy `.env.example` to `.env`, adjust the values, and start the stack manually:

```sh
cp .env.example .env
docker compose up -d
```

### Parent Stack Mode

To integrate Medusa into a parent homelab stack that provides an external `homelab_net` network:

```sh
./install-parent.sh --music-dir "/path/to/music" --playlists-dir "/path/to/playlists"
```

Start with both Compose files:

```sh
docker compose -f docker-compose.yml -f compose.parent.yml up -d
```

---

## Essential Commands

### Docker Management

```sh
# Start the standalone stack in detached mode
docker compose up -d

# View real-time Navidrome service logs
docker logs -f navidrome

# Restart the Navidrome container
docker restart navidrome

# Check container health and port status
docker ps
```

### Tailscale Funnel (Public HTTPS Access)

```sh
# Expose Navidrome via Tailscale Funnel in the background
tailscale funnel --bg 4533

# Check status of active Funnel endpoints and URLs
tailscale funnel status

# Check general Tailscale mesh status
tailscale status
```

### Metadata & Tagging (MusicBrainz Picard)

```sh
# Launch MusicBrainz Picard GUI from terminal
picard ./music/
```

---

## Repository Layout

| Path | Purpose & Function |
| --- | --- |
| `docker-compose.yml` | Standalone Navidrome service definition (`medusa_net`). |
| `compose.parent.yml` | Parent-stack network override attaching to external `homelab_net`. |
| `install.sh` | Interactive/non-interactive standalone installer. |
| `install-parent.sh` | Parent-stack installer writing `.env` and a service `.manifest`. |
| `.env.example` | Reference environment configuration template. |
| `./music/` | Default host music directory (override with `MUSIC_DIR`, mounted read-only at `/music`). |
| `./playlists/` | Default host playlists directory (override with `PLAYLISTS_DIR`, mounted read-only at `/playlists`). |
| `./data/navidrome/` | Persistent SQLite database (`navidrome.db`) and cached album artwork (mounted at `/data`). |

---

Trigger a Quick Scan in Navidrome Settings after adding or modifying playlist files.
