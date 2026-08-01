# 🎵 Navidrome, Tailscale Funnel & Picard Music Stack

A high-performance, self-hosted streaming media setup powered by **Navidrome**, **Tailscale Funnel**, and **Docker**.

---

## 🛠️ Essential Commands

### 🐳 Docker Management
```fish
# Start the media server stack in detached mode
docker compose up -d

# View real-time Navidrome service logs
docker logs -f navidrome

# Restart the Navidrome container
docker restart navidrome

# Check container health and port status
docker ps
```
🌐 Tailscale Funnel (Public HTTPS Access)
Code snippet
```fish
# Expose Navidrome to the public internet securely via Tailscale Funnel
tailscale funnel 4533

# Check status of active Funnel endpoints and URLs
tailscale funnel status

# Check general Tailscale mesh status
tailscale status
```
🏷️ Metadata & Tagging (MusicBrainz Picard)
```
# Launch MusicBrainz Picard GUI from terminal
picard ./path_to_musics/
```
📂 Repository Layout
Folder / Path	Purpose & Function
/	Compose files, Tailscale configuration, and main documentation.
/Music/	Media library organized and tagged via MusicBrainz Picard.
/Playlists/	Manual .m3u playlist files and JSON-based .nsp Smart Playlists.
/Navidrome-Data/	Persistent SQLite database (navidrome.db) and cached album artwork.


---
Trigger a Quick Scan in Navidrome Settings after adding or modifying playlist files.


---

