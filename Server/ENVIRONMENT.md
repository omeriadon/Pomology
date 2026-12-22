# Deployment environment variables

What to put in Dokploy's environment list for `pomology-server`. `compose.yaml` passes everything in that list to the server through `env_file`, so a new variable needs no change there. `.env.example` is the same list as a template.

| Variable | Required | Default | Notes |
|---|---|---|---|
| `POMOLOGY_ADMIN_TOKEN` | yes, in production | none | Bearer secret for `/v1/admin/*` (`Authorization: Bearer <token>`). Production refuses to start without it. In development, unset means no auth with a warning. |
| `APNS_KEY_ID` | for push | none | 10-character Key ID from Apple Developer -> Certificates, Identifiers & Profiles -> Keys (with Apple Push Notifications service enabled). |
| `APNS_TEAM_ID` | for push | none | 10-character Apple Developer Team ID (`P6PV2R9443`). |
| `APNS_BUNDLE_ID` | no | `omeriadon.Pomology` | Main app bundle identifier. Live Activities automatically use `<APNS_BUNDLE_ID>.push-type.liveactivity`. |
| `APNS_PRIVATE_KEY_BASE64` | one of the three key vars | none | Base64-encoded contents of your `AuthKey_<KEY_ID>.p8` file (`base64 -i AuthKey_XXXX.p8 \| tr -d '\n'`). Recommended for Dokploy. |
| `APNS_PRIVATE_KEY` | one of the three key vars | none | Raw PEM contents of the `.p8` file (literal `\n` escapes are automatically converted to newlines). |
| `APNS_PRIVATE_KEY_PATH` | one of the three key vars | none | Path to a mounted `.p8` file on disk. |
| `APNS_SANDBOX_KEY_ID` | no | `APNS_KEY_ID` | Optional separate Key ID for Sandbox (Xcode debug) builds when using Topic-Specific keys. |
| `APNS_SANDBOX_PRIVATE_KEY_BASE64` | no | `APNS_PRIVATE_KEY_BASE64` | Base64-encoded `.p8` file for the Sandbox Topic-Specific key (also supports `APNS_SANDBOX_PRIVATE_KEY` and `APNS_SANDBOX_PRIVATE_KEY_PATH`). |
| `POMOLOGY_CONTACT_EMAIL` | before release | none | Public email address shown on the privacy policy at `/privacy`. |
| `POMOLOGY_DATA_DIR` | no | `./data` locally, `/data` in Docker | Directory where `state.json` (device & Live Activity tokens) is stored. Mounted as `pomology-data` in `compose.yaml`. |
| `HOST` | no | `127.0.0.1` | Bind address for local `swift run`. Docker overrides this to `0.0.0.0`. |
| `PORT` | no | `8080` | Port for local `swift run`. Docker overrides this to `8080`. |

## Behind Dokploy

- Create a **Compose** service pointing at this repo with Compose Path `Server/compose.yaml` (or a Dockerfile service with Build Path `Server` and Dockerfile `Server/Dockerfile`).
- Point your domain (e.g. `push.pomology.app`) at service `pomology-server`, container port `8080`. Nothing is published to the host.
- Run one instance only: token registrations are stored in `state.json` on the `pomology-data` volume.
- Both `development` (Xcode debug builds -> `api.sandbox.push.apple.com`) and `production` (TestFlight / App Store -> `api.push.apple.com`) APNs environments are supported simultaneously using the same `.p8` key.
