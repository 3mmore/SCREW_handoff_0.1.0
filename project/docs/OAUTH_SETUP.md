# Google sign-in status and required configuration

Google sign-in is deliberately disabled in the app. Guest accounts are real backend accounts, but this repository does not yet contain a provider identity-linking endpoint, OAuth client IDs, redirect handling, token verifier, or a Google account mapping in the persistent player record. A client-only success response would be unsafe and misleading, so the UI does not claim Google login works.

## Configuration required before enabling it

1. Create a Google Cloud project and configure the OAuth consent screen.
2. Create an OAuth 2.0 **Web application** client. Add the exact HTTPS Pages origin under Authorized JavaScript origins, and the actual callback URL used by the selected Flutter OAuth library under Authorized redirect URIs. Do not enter a Quick Tunnel URL here; it changes on each tunnel launch.
3. Supply the Web client ID to the Flutter web build as a build-time configuration value. Never put a client secret in Flutter or in a Pages artifact.
4. Add a backend OAuth-exchange endpoint which verifies Google's signed ID token (signature, issuer, audience, expiry, and nonce) server-side, then links the stable Google `sub` identifier to a player and issues the existing SCREW bearer token. Persist the provider subject with a uniqueness constraint; do not use email as the primary identity key.
5. Define account-linking and recovery behavior for a guest that signs into Google, plus CSRF/state/nonce checks and token rotation. Keep the endpoint behind the existing server and origin configuration.
6. Add tests for valid token exchange, invalid signature/audience/expiry, replayed state/nonce, duplicate linked accounts, and guest-to-Google linking before enabling the button.

The current project has no Google OAuth credentials and no deployed callback origin supplied by the owner. Therefore no provider flow can be enabled or live-tested in this workspace. Facebook and Apple sign-in controls have been removed rather than left as nonfunctional buttons.
