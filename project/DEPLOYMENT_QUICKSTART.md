# Windows-hosted, zero-cost launch

The active deployment path is the no-paid-hosting Windows setup: backend bound to localhost, Cloudflare Quick Tunnel for HTTPS/WSS, and static Flutter Web hosted on Cloudflare Pages free. Follow `WINDOWS_FREE_HOSTING.md` for commands and limitations. Do not use the older paid Render instructions in `backend/DEPLOYMENT.md` for this zero-budget setup.

This workspace contains scripts in `tools/windows/` and a tested backend protocol integration test. No public tunnel or Pages project has been created; account owner action is required before real-device testing.
