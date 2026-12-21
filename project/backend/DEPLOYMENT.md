# SCREW backend deployment

The service is a standalone Dart HTTP/WebSocket process. It has **not** been deployed publicly from this workspace. Host it behind a TLS-terminating reverse proxy (Caddy, nginx, or a managed HTTPS load balancer) and persist `/data` across restarts. The reverse proxy must forward HTTP/1.1 WebSocket upgrades on `/v1/ws` and preserve `Upgrade`/`Connection` headers. Use HTTPS for the Flutter site and WSS for `/v1/ws`.

## Local run

From the repository root, with Dart/Flutter installed:

```sh
export SCREW_BIND=0.0.0.0 SCREW_PORT=8765
export SCREW_DATA_FILE="$PWD/.local/screw-data.json"
export SCREW_TURN_SECONDS=40
export SCREW_ALLOWED_ORIGINS='*' # local development only
 dart run backend/bin/server.dart
```

Set the Web build endpoint (no trailing path):

```sh
flutter build web --release --dart-define=SCREW_SERVER_URL=https://play.example.com
```

Same-origin deployment is preferred: serve the Flutter build and proxy `/v1/*` plus `/health` to the service. For separate origins, set `SCREW_ALLOWED_ORIGINS` to a comma-separated exact list, e.g. `https://game.example.com`; do not use `*` on a public production deployment. Non-browser clients without an `Origin` header remain supported. The service itself is plain HTTP; terminate TLS at the proxy.

## Docker

Build from repository root:

```sh
docker build -f backend/Dockerfile -t screw-backend .
mkdir -p ./screw-data
docker run --name screw-backend --restart unless-stopped \
  -p 127.0.0.1:8765:8765 -v "$PWD/screw-data:/data" \
  -e SCREW_ALLOWED_ORIGINS='https://game.example.com' \
  -e SCREW_TURN_SECONDS=40 screw-backend
```

Place a TLS reverse proxy in front of the bound localhost port and route `/v1/ws` with WebSocket support. Keep `/data` on a durable volume with restricted access and backups. Guest bearer tokens are stored as SHA-256 hashes; the data file still contains account/friend records and should be protected. There is no rate limiting, abuse moderation, horizontal scaling, or multi-instance shared session store yet; run a single service instance until those are implemented. The service persists guest records and full active room/match snapshots in one atomically-renamed JSON file (`schemaVersion: 1`); version-0 guest-only files migrate on load by retaining players and initializing no rooms. This is single-instance file storage, not a transactional database. Keep one backend process, back up the volume, and do not share the file across replicas.

## Client access

- Windows laptop: open the deployed HTTPS site in a current browser. For local testing, open the Flutter Web build served from a local web server and configure the backend URL; `localhost` is only reachable from the same machine.
- iPhone Safari: open the public HTTPS site. Use Safari's Share → Add to Home Screen for standalone launch. The site must be HTTPS, and its backend must be publicly reachable by DNS/routing and accept WSS. A public URL/certificate/host is not provisioned by this repository, so internet access is not yet live or verified.
