# SCREW on Windows — English

## One-click public online session

1. Extract the complete project ZIP into a **new folder**. Do not extract over an existing SCREW checkout.
2. Install Flutter stable and add its `bin` directory to PATH, Dart via Flutter, Python 3, and Cloudflare `cloudflared.exe` on PATH. A network connection is required for dependencies and the Quick Tunnels.
3. Double-click `START_SCREW.bat`. Approve PowerShell only for this process if prompted.
4. Wait for the launcher to print **Public game URL (share this only)**. Send that full URL to friends. It embeds the current backend tunnel URL in the `?server=` runtime parameter; friends do not configure the backend.
5. Leave the launcher window and laptop online/awake. The app/backend/tunnels stop working if the laptop sleeps or disconnects.
6. Double-click `STOP_SCREW.bat` to stop only the recorded SCREW processes. The player database under `%LOCALAPPDATA%\SCREW\screw-data.json` is kept.

The game URL and backend Quick Tunnel URL are newly generated at every launch. Always share the newly printed game URL. No Pages project, domain, router port-forward, or production deployment is required for this laptop testing mode. This is a temporary zero-cost Quick Tunnel, not an uptime-guaranteed hosting service.

## Local-only mode and health checks

The launcher binds the backend to loopback `127.0.0.1:8765` and the static frontend to `127.0.0.1:8080`; these local endpoints are not intended for friends outside the laptop. Local health check in PowerShell:

```powershell
Invoke-RestMethod http://127.0.0.1:8765/health
Invoke-WebRequest http://127.0.0.1:8080/ -Method Head
```

Expected backend response includes `ok: true`. The launcher also checks both endpoints before printing readiness, then requests the backend health endpoint through its public HTTPS tunnel. Public frontend access is the printed public game link.

## Logs / troubleshooting

Logs and the process ownership record live outside the project at `%LOCALAPPDATA%\SCREW\logs` and `%LOCALAPPDATA%\SCREW\runtime.json`. Check `startup.log`, `backend.log`, `backend-tunnel.log`, `frontend.log`, and `frontend-tunnel.log`.

- **Flutter/Dart not found:** install Flutter, add its `bin` directory to PATH, and reopen the launcher.
- **cloudflared not found:** install Cloudflare Tunnel and add the directory containing `cloudflared.exe` to PATH.
- **Python not found:** install Python 3 with the `py` launcher or `python.exe` on PATH.
- **Port busy:** the launcher will report the occupied port and PID and will not kill that unrelated process. Close the app using it, then retry.
- **Quick Tunnel unavailable:** check internet access and Cloudflare availability, then use `STOP_SCREW.bat` and relaunch. URLs are ephemeral.
- **Build or dependency failure:** review the first error in `startup.log` and the corresponding detailed output log. Ensure `flutter pub get` can reach pub.dev.
- **Frontend opens but online sign-in fails:** use the full printed game URL, not the bare frontend tunnel. The `?server=` parameter sets the fresh backend URL.
- **Players drop when laptop sleeps:** keep the computer awake and online for the whole match.

Do not share `screw-data.json`, bearer tokens, or private runtime data. The runtime manifest contains temporary PIDs and URLs and is not part of source control.

## iPhone Safari / PWA

Open the HTTPS public game URL in Safari. Safari can use Share → Add to Home Screen where supported. This is the Flutter Web/PWA experience, not a native iOS app. Background suspension can interrupt WebSockets; returning to the app relies on the online client's reconnect behavior. Real iPhone Safari testing is still required before claiming device-specific compatibility.

## Stop and restart

Use `STOP_SCREW.bat` before restarting. It checks recorded process identities and will not intentionally terminate unrelated Python, Dart, or cloudflared instances. If a process exited unexpectedly, inspect the logs and remove a stale runtime record only after confirming none of its listed processes belong to a live SCREW instance.
