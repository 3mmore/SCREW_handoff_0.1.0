# Zero-cost Windows-hosted testing

This is the agreed temporary architecture: a local-only backend on the Windows laptop, Cloudflare Quick Tunnel for public HTTPS/WSS, and Cloudflare Pages free static hosting. No paid hosting and no router port forwarding. The Quick Tunnel hostname is temporary and changes when restarted; use the fresh share link for each tunnel session. The laptop, backend, and tunnel window must stay online for friends to play.

## Local Windows backend

Unzip `SCREW-Windows-hosting.zip`. From PowerShell at the extracted project root:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\tools\windows\Start-ScrewBackend.ps1 -PagesOrigin 'https://screw-game-cl7.pages.dev'
```

The script binds only `127.0.0.1:8765`, uses a persistent file under `%LOCALAPPDATA%\SCREW\screw-data.json`, sets the 40-second timer and exact Pages CORS origin, and runs the server in the foreground. It does not open Windows Firewall or bind to the LAN. Check it from another PowerShell window:

```powershell
Invoke-RestMethod http://127.0.0.1:8765/health
```

Expected JSON has `ok: true`.

## Temporary public tunnel

Install Cloudflare `cloudflared` and add it to PATH. With the backend still running, open a second PowerShell window in the project root:

```powershell
.\tools\windows\Start-ScrewTunnel.ps1
```

The script checks local health then starts a Cloudflare Quick Tunnel targeting only `127.0.0.1:8765`. Copy the generated `https://....trycloudflare.com` hostname. The same endpoint supports `/v1/*` HTTP and `/v1/ws` WebSocket upgrades. Do not close this window while playing. Never forward port 8765 on the router or expose it with a Windows firewall rule.

## Publish the Flutter Web app on free Cloudflare Pages

Requirements: Flutter SDK, Node.js/npm, a free Cloudflare account. No domain or payment card should be required for Pages Direct Upload / Quick Tunnel. From another PowerShell window at the project root:

```powershell
flutter pub get
flutter build web --release --no-wasm-dry-run
npx wrangler login
npx wrangler pages project create screw-game
npx wrangler pages deploy build/web --project-name screw-game
```

Run `project create` only once. Based on the deployment URL supplied for this project, the stable project origin is expected to be `https://screw-game-cl7.pages.dev` (the per-deployment URL has an additional hash prefix). Confirm the stable host in Cloudflare Pages. If it differs, pass that exact HTTPS origin to the backend script with `-PagesOrigin 'https://ACTUAL-NAME.pages.dev'`.

The built app supports a runtime server override, so no source edit or rebuild is required when a Quick Tunnel URL changes. After copying the tunnel hostname `https://TUNNEL.trycloudflare.com`, open and share this encoded link:

```text
https://screw-game-cl7.pages.dev/?server=https%3A%2F%2FTUNNEL.trycloudflare.com
```

Replace only `TUNNEL.trycloudflare.com` with the actual host and URL-encode it if it differs. Each friend's first visit to that link stores the server origin and a distinct guest bearer token in that browser's persistent preferences. Later refreshes reuse the guest token. When the laptop/tunnel restarts and gets a different Quick Tunnel URL, share the newly constructed link; each device should open it once so the client updates its saved server URL.

## Operating constraints

- Quick Tunnels are temporary testing URLs, not reliable permanent hosting; tunnel URL changes after restart, and Cloudflare gives no uptime guarantee for a Quick Tunnel.
- The laptop must remain awake and online. Disable sleep during a match; closing either foreground window stops service/tunnel.
- The local JSON database survives backend process restarts and is not exposed as a public file. Back it up from `%LOCALAPPDATA%\SCREW\screw-data.json` when the backend is stopped.
- Pages serves only the Flutter static frontend. API and WebSocket traffic goes through the tunnel to the laptop backend.
- We have tested the backend protocol locally with independent WebSocket clients and the Web build locally. This environment cannot execute Windows PowerShell or real iPhone Safari, and no public tunnel/Page has been created; those real-device/network checks remain for the account owner to perform.
